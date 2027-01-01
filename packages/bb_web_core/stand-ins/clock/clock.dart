// What a web page needs of package:clock: the browser's own time.
class Clock {
  const Clock();
  DateTime now() => DateTime.now();
  Stopwatch stopwatch() => Stopwatch();
}

const clock = Clock();
