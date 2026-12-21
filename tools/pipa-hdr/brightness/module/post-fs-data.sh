#!/system/bin/sh
# Hybrid Mount can reset the label on installation. Repair only our copy.
file=${0%/*}/system/vendor/etc/displayconfig/display_id_0.xml
chcon u:object_r:vendor_configs_file:s0 "$file"
