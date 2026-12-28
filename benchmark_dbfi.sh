echo "=== Building dbfi ==="

bin/bfc tests/dbfi.bf build/dbfi --time

echo ""
echo "=== Running speed test ==="

time printf '%s' "+++++++++++++++++[>+++++++++++++++<-]>[>+++++++++++++++++[>+++++++++++++++<-]<-]>>>++++++++[<++++++>-]<.!" | build/dbfi
