#!/bin/zsh
# Retakes the pictures in the documents from the app itself, in the iPhone simulator that test/app.mjs makes for the tests.
# The journeys in ios/Journeys take one at every step, so a picture shows what a person sees at that point. Those that a page shows are kept, under the name they have there.
# The times on them are written the way that simulator writes them, with a 12-hour clock.
set -e
here=${0:A:h}; out=$here/screens; raw=$(mktemp -d); trap 'rm -rf $raw' EXIT
wanted=($(grep -ohE 'screens/[a-z0-9-]+\.jpg' $here/../README.md $here/../DESIGN.md $here/*.md | sort -u))
TEST_RUNNER_SHOTS=$raw node $here/../test/app.mjs 'JourneyTests/onAPhone(_:)'
for picture in ${wanted:t:r}; do [[ -f $raw/$picture.png ]] || { print -u2 "No journey takes a picture called $picture"; exit 1; }; done
rm -f $out/*.jpg; mkdir -p $out
for picture in ${wanted:t:r}; do sips -s format jpeg -s formatOptions 82 --resampleWidth 603 $raw/$picture.png --out $out/$picture.jpg > /dev/null; done
print "$#wanted pictures in docs/screens"
