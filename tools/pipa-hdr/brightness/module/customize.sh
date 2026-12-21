#!/system/bin/sh
target=/vendor/etc/displayconfig/display_id_0.xml
[ -f "$target" ] || abort "Missing $target"
case "$(sha256sum "$target" | cut -d ' ' -f1)" in
  fde6eb7314cc172a1b2ad7d450ef86bb5afc661abd09468e32453489c6e15b5e|cf14e93cad9d59024ad67a744b34307a3e4ea08974e981b8b60f5fff3f595b81) ;;
  *) cmp -s "$target" "$MODPATH/system$target" || abort "Unknown display configuration. Check the ROM and brightness curve." ;;
esac
ui_print "Pipa display 0: HDR ratio 2.25, HBM enabled"
set_perm "$MODPATH/system$target" 0 0 0644 u:object_r:vendor_configs_file:s0
