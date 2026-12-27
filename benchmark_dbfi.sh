echo "=== Building dbfi ==="

bin/bfc tests/dbfi.bf build/dbfi

echo ""
echo "=== Running speed test ==="

time printf '%s' "+++++++++++++++++[>+++++++++++++++<-]>[>+++++++++++++++++[>+++++++++++++++<-]<-]>>>++++++++[<++++++>-]<.!" | build/dbfi
