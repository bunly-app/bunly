// Only intervals between two moving frames count. Never include background time.
export function frameWindow() {
  let last;
  let elapsed = 0;
  const intervals = [];
  return (now, walking) => {
    const start = last;
    last = walking ? now : undefined;
    if (start === undefined || !walking || now <= start) return;
    intervals.push(now - start);
    elapsed += now - start;
    if (elapsed < 60000) return;
    intervals.sort((a, b) => a - b);
    const stats = {
      frames: intervals.length,
      p95: Math.round(intervals[Math.ceil(intervals.length * 0.95) - 1] * 100) / 100,
      max: Math.round(intervals[intervals.length - 1] * 100) / 100,
    };
    elapsed = 0;
    intervals.length = 0;
    return stats;
  };
}
