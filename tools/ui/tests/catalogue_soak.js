'use strict';

// Distinguish correct results from timely ones. Measure the actual list
// creation, excluding reference SQL, writes, validation and final quick_check.
module.exports = function checkCatalogueSoak(output, minutes, mixed, limitMs) {
  const names = ['all', 'title', 'author', 'series', 'publisher-series'];
  const times = names.map(() => []);
  const samples = [...output.matchAll(/^SOAK round=(\d+) elapsed_ms=(\d+)/gm)];
  const writes = [...output.matchAll(/^MIXED verified round=(\d+)/gm)];
  const queries = [...output.matchAll(/^ACTUAL query=(\d+) trial=1 ms=(\d+) rows=\d+ cpu_ms=(\d+)/gm)];
  if (!output.includes('SOAK start minutes=' + minutes + ' mixed=' + Number(mixed)) ||
      samples.length < 4 || Number(samples.at(-1)[2]) < minutes * 60000 ||
      writes.length !== (mixed ? samples.length : 0) || queries.length !== samples.length * names.length)
    throw Error('Incomplete catalogue soak. Check the duration, write checks and native test build.');
  for (const [i, sample] of samples.entries()) {
    const round = i + 1;
    const start = i ? samples[i - 1].index : -1;
    const end = mixed ? writes[i].index : sample.index;
    if (Number(sample[1]) !== round || (mixed && (writes[i][1] !== sample[1] || end >= sample.index)))
      throw Error('Missing or misplaced catalogue checks for round ' + round);
    for (let k = 0; k < names.length; ++k) {
      const row = queries[i * names.length + k];
      if (Number(row[1]) !== k || row.index <= start || row.index >= end)
        throw Error('Missing or misplaced catalogue query ' + names[k] + ' in round ' + round);
      times[k].push({round, ms: Number(row[2]), cpu: Number(row[3])});
    }
  }

  const threshold = limitMs || 15000;
  let slow = 0;
  for (const [k, list] of times.entries()) {
    list.sort((a, b) => a.ms - b.ms);
    const n = list.length, worst = list[n - 1];
    const median = (list[Math.floor((n - 1) / 2)].ms + list[Math.floor(n / 2)].ms) / 2;
    const p95 = list[Math.ceil(n * 0.95) - 1].ms;
    const count = list.filter(q => q.ms > threshold).length;
    slow += count;
    console.log('SOAK timing ' + names[k] + ' n=' + n + ' median_ms=' + median + ' p95_ms=' + p95 +
      ' max_ms=' + worst.ms + ' round=' + worst.round + ' cpu_ms_at_max=' + worst.cpu + ' slow=' + count);
  }
  if (slow) {
    const message = slow + ' catalogue list builds exceeded ' + threshold + ' ms.';
    if (limitMs) throw Error(message);
    console.warn('WARNING: ' + message);
  }
};
