#!/bin/bash
# Diagnóstico profundo para iOS 12: compara lo que la app pide a cada biblioteca Swift
# contra lo que de verdad trae la versión para iOS 12 (las que van en Frameworks/).
APP=$1; BIN="$APP/$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$APP/Info.plist")"
OUT=diag.txt; : > $OUT
echo "Bibliotecas fuertes:" >> $OUT; otool -l "$BIN" | grep -A2 "cmd LC_LOAD_DYLIB" | awk '/name/{print "  "$2}' >> $OUT
echo "Comandos de carga:" >> $OUT; otool -l "$BIN" | awk '/cmd LC_/{print $2}' | sort | uniq -c >> $OUT
echo "Secciones raras:" >> $OUT; otool -l "$BIN" | grep -E "sectname __(init_offsets|objc_selrefs|swift5_typeref)" | sort -u >> $OUT
otool -l "$BIN" | grep -q LC_DYLD_CHAINED_FIXUPS && echo "FALLA · usa chained fixups (iOS 13.4+)" >> $OUT
otool -l "$BIN" | grep -q "__init_offsets" && echo "FALLA · usa __init_offsets (iOS 14+)" >> $OUT
for L in "$APP"/Frameworks/libswift*.dylib; do
  N=$(basename "$L")
  nm -gU "$L" 2>/dev/null | awk '{print $3}' | sort -u > /tmp/exp.txt
  # Símbolos que la app importa (sin "weak") desde esa biblioteca.
  dyld_info -imports "$BIN" 2>/dev/null | grep -F "(from ${N%.dylib})" | grep -v "weak" | awk '{print $1}' > /tmp/imp_raw.txt
  sort -u /tmp/imp_raw.txt > /tmp/imp.txt
  MISS=$(comm -23 /tmp/imp.txt /tmp/exp.txt | head -25)
  C=$(comm -23 /tmp/imp.txt /tmp/exp.txt | wc -l | tr -d ' ')
  echo "$N: importa $(wc -l < /tmp/imp.txt | tr -d ' '), faltan en iOS 12: $C" >> $OUT
  [ -n "$MISS" ] && echo "$MISS" | sed 's/^/    /' >> $OUT
done
echo "Clases de Apple pedidas sin «weak»:" >> $OUT
# En iOS 12 estas clases viven en Foundation o UIKit; si quedan ligadas a otra biblioteca, la app no abre.
dyld_info -imports "$BIN" 2>/dev/null | grep "OBJC_CLASS" | grep -v weak | awk '{print $1" "$3}' | sed 's/_OBJC_CLASS_\$_//; s/)//' | sort -u > /tmp/cls.txt
BADC=$(awk '($2=="CoreFoundation" && $1!="NSObject") || ($1 ~ /^NSLayout/ && $2!="UIKit") {print}' /tmp/cls.txt | grep -vE "^__NS|^NSObject")
if [ -n "$BADC" ]; then echo "FALLA · clases ligadas a una biblioteca equivocada para iOS 12:" >> $OUT; echo "$BADC" | sed 's/^/    /' >> $OUT; else echo "OK · clases ligadas donde iOS 12 las tiene" >> $OUT; fi
echo "Xcode: $(xcodebuild -version | head -1)" >> $OUT
MSG=$(head -150 $OUT | sed 's/%/%25/g' | awk '{printf "%s%%0A", $0}')
if grep -q FALLA $OUT; then echo "::error title=Diagnóstico iOS 12::$MSG"; else echo "::notice title=Diagnóstico iOS 12::$MSG"; fi
