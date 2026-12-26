"""Train the single-character fallback locally, without camera or learner data."""
import argparse
import json
import hashlib
from pathlib import Path
import random
import time
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import torch
from torch import nn
from torch.nn import functional as F

ROOT = Path(__file__).resolve().parents[2]
SEED = 31227
OUT = ROOT / "build/tutor/glyph"
OUT.mkdir(exist_ok=True, parents=True)
parser=argparse.ArgumentParser()
parser.add_argument('--with-ndl',action='store_true')
parser.add_argument('--cnn',action='store_true')
args=parser.parse_args()
if args.cnn and not args.with_ndl:
    parser.error('--cnn requires --with-ndl')
torch.set_num_threads(3)
torch.manual_seed(SEED)
random.seed(SEED)
device = "cuda" if torch.cuda.is_available() else "cpu"
print("device", device, flush=True)
# Freeze the Bunly vocabulary used for training so catalog edits do not alter label IDs.
alphabet=(ROOT/'tool/ocr/glyph_vocab.txt').read_text(encoding='utf8').strip()
# Both training and held-out designs are locally installed Noto JP families.
def font_images(family, weight):
    font = ImageFont.truetype("C:/Windows/Fonts/"+family+"-VF.ttf",64)
    font.set_variation_by_axes([weight])
    images=[]
    for char in alphabet:
        img=Image.new("L",(100,112))
        ImageDraw.Draw(img).text((10,0),char,font=font,fill=255)
        box=img.getbbox()
        if not box:
            raise ValueError(char)
        img=img.crop(box)
        side=max(img.size)
        tile=Image.new("L",(side,side))
        tile.paste(img,((side-img.width)//2,(side-img.height)//2))
        images.append(np.array(tile.resize((32,32), Image.Resampling.BILINEAR)))
    return torch.from_numpy(np.stack(images)).to(device).float().unsqueeze(1)/255

# Normalize the foreground after a tight square crop; identical scaling in Dart.
def prep(x):
    x=x.flatten(1)
    x=x-x.mean(1,keepdim=True)
    return x/x.square().mean(1,keepdim=True).sqrt().clamp_min(.035)

def sample(images, n, test=False):
    label=torch.arange(n,device=device)%len(alphabet) if test else torch.randint(len(alphabet),(n,),device=device)
    idx=torch.randint(len(images),(n,),device=device)
    x=images[idx,label]
    t=torch.rand(n,6,device=device)*2-1
    theta=t*torch.tensor([.095,.095,.077,.095,.095,.077],device=device)
    theta[:,0]+=1.0
    theta[:,4]+=1.0
    grid=F.affine_grid(theta.view(n,2,3), (n,1,24,24),align_corners=False)
    x=F.grid_sample(x,grid,align_corners=False)
    blurred=F.avg_pool2d(x,3,1,1)
    x=torch.lerp(x,blurred,torch.rand(n,1,1,1,device=device)*.56)
    return prep(x+torch.randn_like(x)*torch.rand(n,1,1,1,device=device)*.063),label

start=time.time()
train=torch.stack([font_images('NotoSansJP',w) for w in [300,400,500,650,800]])
holdout=torch.stack([font_images('NotoSerifJP',w) for w in [400,650]])
print("classes",len(alphabet),flush=True)
def scans(shard):
    with np.load(OUT/f'ndl-{shard}.npz',allow_pickle=False) as data:
        ix=[i for i,c in enumerate(data['labels']) if c in alphabet]
        labels=torch.tensor([alphabet.index(ch) for ch in data['labels'][ix]],device=device)
        imgs=torch.from_numpy(data['images'][ix]).to(device).float().unsqueeze(1)/255
        return imgs,labels,set(data['books'])
def evaluate_scans(net,imgs,labels):
    all_top=[]
    for block in imgs.split(256):
        x=prep(F.interpolate(block,size=(24,24),mode='bilinear',align_corners=False))
        all_top.append(net(x).topk(3).indices)
    rank=torch.cat(all_top)
    return {'n':len(labels),'classes':len(labels.unique()),'top1':int((rank[:,0]==labels).sum()),'top3':int((rank==labels[:,None]).any(1).sum())}
if args.with_ndl:
    real,targets,train_books=scans(2)
    test,test_targets,test_books=scans(0)
    if args.cnn:
        extra,extra_labels,more=scans(1)
        real=torch.cat([real,extra])
        targets=torch.cat([targets,extra_labels])
        train_books.update(more)
        test,test_targets,test_books=scans(3)
    assert not train_books.intersection(test_books)

model=nn.Sequential(nn.Linear(576,320),nn.ReLU(),nn.Linear(320,len(alphabet))).to(device)
if args.cnn:
    assert args.with_ndl
    def conv(cin,cout):
        return [nn.Conv2d(cin,cout,3,padding=1,bias=False),nn.BatchNorm2d(cout),nn.ReLU()]
    model=nn.Sequential(nn.Unflatten(1,(1,24,24)),*conv(1,16),nn.MaxPool2d(2),
        *conv(16,32),nn.MaxPool2d(2),*conv(32,48),nn.Flatten(),nn.Linear(48*6*6,len(alphabet))).to(device)
    torch.backends.cudnn.benchmark=False
optim=torch.optim.AdamW(model.parameters(),lr=.002)
steps=2400 if args.cnn else 1800
schedule=torch.optim.lr_scheduler.CosineAnnealingLR(optim,steps)
for step in range(steps):
    x,y=sample(train,192 if args.cnn else 384)
    if args.with_ndl:
        new_x,idx=sample(real.unsqueeze(0),64 if args.cnn else 96)
        x=torch.cat((x,new_x))
        y=torch.cat((y,targets[idx]))
    optim.zero_grad(set_to_none=True)
    loss=F.cross_entropy(model(x),y)
    loss.backward()
    optim.step()
    schedule.step()
    if step%300==0:
        print(step,float(loss),flush=True)

model.eval()
with torch.no_grad():
    count=0
    first=0
    top3=0
    for _ in range(12):
        x,y=sample(holdout,len(alphabet),True)
        choices=model(x).topk(3).indices
        count+=len(y)
        first+=(choices[:,0]==y).sum().item()
        top3+=(choices==y[:,None]).any(1).sum().item()
    if args.cnn:
        from torch.nn.utils.fusion import fuse_conv_bn_eval
        for i in [1,5,9]:
            model[i]=fuse_conv_bn_eval(model[i],model[i+1])
            model[i+1]=nn.Identity()
    result={'seed':SEED,'classes':len(alphabet),'train':'Noto Sans JP, synthetic','holdout':'Noto Serif JP, synthetic','examples':count,'top1':first,'top3':top3,'steps':steps,'elapsedSec':round(time.time()-start,2)}
    if args.with_ndl:
        result['train_books']=len(train_books)
        result['test_books']=len(test_books)
        result['train_crops']=len(targets)
        result['test_crops']=evaluate_scans(model,test,test_targets)
        raw=(OUT/'synthetic.bin').read_bytes()
        assert raw[:4]==b'BNG1'
        assert list(np.frombuffer(raw,dtype='<u4',offset=12,count=len(alphabet)))==list(map(ord,alphabet))
        baseline=nn.Sequential(nn.Linear(576,320),nn.ReLU(),nn.Linear(320,len(alphabet))).to(device)
        offset=12+len(alphabet)*4
        for tensor in baseline.parameters():
            tensor.copy_(torch.from_numpy(np.frombuffer(raw,dtype='<f4',offset=offset,count=tensor.numel()).copy()).view_as(tensor))
            offset+=tensor.numel()*4
        result['synthetic_baseline_on_test_crops']=evaluate_scans(baseline,test,test_targets)
    if args.cnn:
        previous=(OUT/'glyph.bin').read_bytes()
        offset=12+len(alphabet)*4
        for tensor in baseline.parameters():
            tensor.copy_(torch.from_numpy(np.frombuffer(previous,dtype='<f4',offset=offset,count=tensor.numel()).copy()).view_as(tensor))
            offset+=tensor.numel()*4
        result['mlp_ndl_baseline']=evaluate_scans(baseline,test,test_targets)
        result['train']='Noto Sans JP + NDL 1,2'
        result['holdout']='Noto Serif JP + NDL 3'
        result['train_per_step']=256
        result['architecture']='conv16,pool,conv32,pool,conv48,dense'
    probe=prep(F.interpolate(holdout[0],size=(24,24),mode="bilinear",align_corners=False))
    logits=model(probe)
    ids=[alphabet.index(ch) for ch in '週末日本語映画駅']
    # Parity probes are normalized numeric arrays, never learner input.
    (OUT/'probe.json').write_text(json.dumps([{'expected':alphabet[i],'features':[round(v,6) for v in probe[i].tolist()],'best':alphabet[int(logits[i].argmax())],'maxLogit':float(logits[i].max())} for i in ids]),encoding='utf8')
    pack=bytearray(b'BNG2' if args.cnn else b'BNG1')
    pack+=np.array([len(alphabet),1728 if args.cnn else 320],dtype='<u4').tobytes()
    pack+=np.array(list(map(ord,alphabet)),dtype='<u4').tobytes()
    for tensor in model.parameters():
        pack+=tensor.detach().cpu().numpy().astype('<f4').tobytes()
    result['sha256']=hashlib.sha256(pack).hexdigest()
    (OUT/('cnn.bin' if args.cnn else 'glyph.bin' if args.with_ndl else 'synthetic.bin')).write_bytes(pack)
    (OUT/('cnn.json' if args.cnn else 'metrics.json' if args.with_ndl else 'synthetic.json')).write_text(json.dumps(result,indent=2),encoding='utf8')
    print(result,flush=True)
