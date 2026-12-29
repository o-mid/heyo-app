/// The live gallery grid sets itemCount to 0, so no thumbnail is built.
int galleryItemCount({required bool hasPath, required int assetCount}) {
  if (!hasPath) {
    return 0;
  }
  if (assetCount < 0) {
    return 0;
  }
  return assetCount;
}
