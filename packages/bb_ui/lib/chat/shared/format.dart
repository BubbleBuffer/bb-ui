// Shared number and time text for the chat widgets: durations, token counts,
// percentages, clock times and clipped text. Not exported from the barrel.

const secondsPerMinute = 60;
const minutesPerHour = 60;
const hoursPerDay = 24;
const daysPerWeek = 7;
const thousand = 1000;
const million = 1000000;

/// From here on a count in thousands drops its decimal: `123k`.
const wholeThousands = 100000;

const bytesPerKb = 1024;
const percent = 100;

/// [n] as two digits, padded with a leading zero (`04`).
String twoDigits(int n) => n.toString().padLeft(2, '0');

/// The local `HH:MM` of [t] (24-hour).
String clockTime(DateTime t) {
  final l = t.toLocal();
  return '${twoDigits(l.hour)}:${twoDigits(l.minute)}';
}

/// [part] as a whole percentage of [whole], rounded to the nearest.
int percentOf(num part, num whole) => (part * percent / whole).round();

/// [text] unchanged up to [max] characters; longer text keeps its first
/// [max] characters followed by `…`.
String clip(String text, int max) =>
    text.length <= max ? text : '${text.substring(0, max)}…';
