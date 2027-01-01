#!/usr/bin/env bash
# Fails when a widget gives all four corners one size. A box takes a shape of
# the theme (context.shape.panel, .field or .ctl) or Radii.uneven(size); a
# mark that is meant to be round takes Radii.pill or BoxShape.circle.
#
# Checked: packages/bb_ui/lib, for Radius.circular(Radii. ... (which includes
# BorderRadius.circular) and Radii.all(. A file on the list below may have
# exactly the number given there; a lower number fails too, so the list stays
# current.
#
# Usage: scripts/check-equal-corners.sh
# Test:  scripts/test-check-equal-corners.sh
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

# <number> <file>: what it is.
allowed='
1 packages/bb_ui/lib/chat/chrome/crew_ledger.dart: a 4 px bar on the row edge
1 packages/bb_ui/lib/chat/composer/question_prompt.dart: a small checkbox
1 packages/bb_ui/lib/choices/color_swatches.dart: what an outline takes off each corner inside it
1 packages/bb_ui/lib/code/code_pane.dart: the scrollbar, drawn by Flutter
1 packages/bb_ui/lib/dialogs/routes.dart: the scrollbar, drawn by Flutter
'

# Perl reads each file whole: the formatter may break a line at the bracket.
git ls-files -z --cached --others --exclude-standard -- packages/bb_ui/lib |
  ALLOWED="$allowed" perl -0777 -e '
    my %want = map { /^(\d+) (\S+):/ ? ($2 => $1) : () } split /\n/, $ENV{ALLOWED};
    my $failed = 0;
    for my $file (split /\0/, <STDIN>) {
      next unless $file =~ /\.dart$/ && open(my $in, "<", $file);
      my $count = () = <$in> =~ /Radius\.circular\(\s*Radii\.|\bRadii\.all\(/g;
      my $want = $want{$file} // 0;
      next if $count == $want;
      print STDERR "$file: $count equal corners, $want on the list\n";
      $failed = 1;
    }
    if ($failed) {
      print STDERR "Use context.shape.panel, .field or .ctl, or Radii.uneven(size).\n";
      exit 1;
    }
    print "No new equal corners in packages/bb_ui/lib.\n";
  '
