"""Local, bounded data preparation. See documents/planning/bunly-tutor/12-OCR-MODEL.md for attribution."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import tarfile
import numpy as np
from PIL import Image
import requests

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/'build/tutor/glyph'
OUT.mkdir(parents=True, exist_ok=True)
BASE = 'https://huggingface.co/datasets/nagohachi/NDL_pdm-ocr-part2_cropped/resolve/92cf4bfb0f3921588d137b4471eebbc8ff0871c1'
LIMIT = 64*1024*1024

SHA256 = (
    "e4030d55bb42dba29824ba3075a57ef19db2bfd6a6e7c4a4e669f443b6a6b4d0",
    "f9b99893fa54ec58968bd5ba3bfb13418be2d8f3d4822ddde938c9a1aff6fea7",
    "7f2318a1c3b84059307e2e37c782eb0d905692f36aefbbb33fe7051d8db3ab1a",
    "60adb8a682abee149a62cba6e84f4656030bffa19463917db4e600ca4c6c3f7e",
    "81982bba2f6bcddccddb28301ec18d1e1f5e4ce878dd0b11e10f2720e8572e4b",
)

def download(shard):
    # Logical split 4 is the next 64 MiB of file 0, reserved after training.
    start = LIMIT if shard == 4 else 0
    part = 0 if shard == 4 else shard
    span = f'{start}-{start + LIMIT - 1}'
    target=OUT/f'ndl-{shard}.part'
    if not target.exists() or target.stat().st_size!=LIMIT:
        with requests.get(f'{BASE}/ndlocr-{part:06d}.tar',headers={'Range':f'bytes={span}'},stream=True,timeout=60) as response:
            if response.status_code!=206 or not response.headers.get('Content-Range','').startswith(f'bytes {span}/'):
                raise RuntimeError('Missing byte range')
            with target.open('wb') as f:
                for block in response.iter_content(262144):
                    f.write(block)
    if target.stat().st_size!=LIMIT:
        raise RuntimeError('Unexpected length')
    if hashlib.sha256(target.read_bytes()).hexdigest()!=SHA256[shard]:
        raise RuntimeError(f'SHA256 mismatch for {target}')
    return target

def pairs(path, offset):
    with path.open('rb') as stream:
        stream.seek(offset)
        yield from read_pairs(stream)

def read_pairs(stream):
    with tarfile.open(fileobj=stream,mode='r:') as archive:
        pending={}
        try:
            for member in archive:
                if member.offset_data+member.size>LIMIT:break
                if not member.isfile() or member.size>2000000:continue
                key,extension=member.name.rsplit('.',1)
                if extension not in ('txt','jpg'):continue
                sample=pending.setdefault(key,{})
                sample[extension]=archive.extractfile(member).read()
                if len(sample)==2:
                    yield key,sample['txt'].decode('utf8').strip(),sample['jpg']
                    del pending[key]
        except tarfile.ReadError:
            if archive.fileobj.tell()<LIMIT-4096:raise

def crops(text,data):
    if not 2<=len(text)<=55 or not re.fullmatch('[ぁ-ゖァ-ヺ一-鿿。、ー々]+',text):return
    img=Image.open(io.BytesIO(data))
    w,h=img.size
    if w*h>3000000 or min(w,h)<20:return
    vertical=h>w
    cross=min(w,h)
    step=max(w,h)/len(text)
    if not .82*cross<=step<=1.36*cross:return
    ink=255-np.array(img.convert('L'))
    if vertical:ink=ink.T
    low,high=np.percentile(ink,[15,98])
    if high-low<65:return
    bw=ink>low+.45*(high-low)
    hist=bw.sum(0)
    cuts=[0]
    for i in range(1,len(text)):
        a,b=round(step*(i-.18)),round(step*(i+.18))
        pos=a+np.argmin(hist[a:b]+np.abs(np.arange(a,b)-i*step)*.18)
        if hist[pos]>max(1,cross*.05):return
        cuts.append(int(pos))
    cuts.append(ink.shape[1])
    for i,ch in enumerate(text):
        if ch in '。、ー々':continue
        patch=ink[:,cuts[i]:cuts[i+1]]
        mask=bw[:,cuts[i]:cuts[i+1]]
        ys,xs=np.where(mask)
        if not len(xs) or mask.mean()<.036 or mask.mean()>.56:continue
        if (xs.max()-xs.min())<.35*step or (ys.max()-ys.min())<.35*cross:continue
        patch=patch[ys.min():ys.max()+1,xs.min():xs.max()+1]
        if vertical:patch=patch.T
        normalized=np.clip((patch.astype('float32')-low)*255/(high-low),0,255).astype('uint8')
        side=max(normalized.shape)
        tile=Image.new('L',(side,side))
        tile.paste(Image.fromarray(normalized),((side-normalized.shape[1])//2,(side-normalized.shape[0])//2))
        yield ch,np.asarray(tile.resize((32,32),Image.Resampling.BILINEAR))

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--audit',action='store_true')
    audit=parser.parse_args().audit
    corpus=(ROOT/'tool/ocr/glyph_vocab.txt').read_text(encoding='utf8').strip()
    seen=set()
    books={}
    for shard in ([0,2,1,3,4] if audit else [0,2,1,3]):
        path=download(shard)
        images,labels,ids=[],[],[]
        print(shard,hashlib.sha256(path.read_bytes()).hexdigest(),flush=True)
        # The first complete tar header in the pinned audit range starts here.
        for key,text,data in pairs(path,34816 if shard==4 else 0):
            book=key.split('/')[1]
            if books.setdefault(book,shard)!=shard:continue
            for char,tile in crops(text,data):
                if char not in corpus:continue
                signature=hashlib.sha256(tile.tobytes()).digest()
                if signature in seen:continue
                seen.add(signature)
                ids.append(book)
                labels.append(char)
                images.append(tile)
        print('glyphs',len(labels),'classes',len(set(labels)),'books',len(set(ids)), flush=True)
        np.savez(OUT/f'ndl-{shard}.npz',images=np.stack(images),labels=np.array(labels),books=np.array(ids))
        if shard in (3,4):
            name='audit' if shard==4 else 'test'
            (OUT/f'{name}.raw').write_bytes(np.stack(images).tobytes())
            (OUT/f'{name}.txt').write_text(''.join(labels),encoding='utf8')

if __name__=='__main__':main()
