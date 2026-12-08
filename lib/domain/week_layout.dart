/// One timed block on the week grid.
class TimedBlock {
  TimedBlock({required this.index, required this.s, required this.e});

  final int index; // index into the caller's list
  final int s; // start minutes
  final int e; // end minutes
  int col = 0;
  int n = 1;
}

/// `layoutCols(evs)` — greedy overlap column assignment, identical to the mock.
List<TimedBlock> layoutCols(List<TimedBlock> evs) {
  evs.sort((a, b) => a.s != b.s ? a.s.compareTo(b.s) : b.e.compareTo(a.e));
  final out = <TimedBlock>[];
  var cluster = <TimedBlock>[];
  var clusterEnd = -1;

  void flush() {
    final cols = <int>[];
    for (final c in cluster) {
      var i = 0;
      while (i < cols.length && cols[i] > c.s) {
        i++;
      }
      while (cols.length <= i) {
        cols.add(0);
      }
      cols[i] = c.e;
      c.col = i;
    }
    for (final c in cluster) {
      c.n = cols.length;
    }
    out.addAll(cluster);
    cluster = <TimedBlock>[];
  }

  for (final c in evs) {
    if (cluster.isNotEmpty && c.s >= clusterEnd) flush();
    cluster.add(c);
    if (c.e > clusterEnd) clusterEnd = c.e;
  }
  if (cluster.isNotEmpty) flush();
  return out;
}
