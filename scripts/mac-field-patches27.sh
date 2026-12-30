#!/usr/bin/env bash
field_patch_prefix="$repo/patches/blood-v0.0.27-mac-field"
field_unmark_accept_patch="$field_patch_prefix-unmark-accept.patch"
field_range_patch="$field_patch_prefix-range.patch"
field_ordered_patch="$field_patch_prefix-ordered.patch"
field_unmark_bind_patch="$field_patch_prefix-unmark-bind.patch"

# Keep the original replay order independent of the profile manifest.
candidate=("$field_unmark_accept_patch" "$field_range_patch" "$field_ordered_patch" "$field_unmark_bind_patch")
