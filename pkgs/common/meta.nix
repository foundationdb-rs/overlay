# The `meta` shared by every package built from upstream's release assets.
#
# `platforms` is the list of systems the series has assets for, so a package
# is not offered (and never silently fetches another architecture's binary)
# where upstream ships nothing.
{
  lib,
  sources,
  version ? sources.version,
}:

{
  homepage = "https://www.foundationdb.org";
  changelog = "https://github.com/apple/foundationdb/releases/tag/${version}";
  license = lib.licenses.asl20;
  # Prebuilt by upstream, not compiled from source.
  sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  platforms = builtins.attrNames sources.linux ++ builtins.attrNames sources.darwin;
}
