// Saves the Shopify catalog on the device so the app opens instantly and
// still works with no signal. Web builds skip this (the browser caches).
export 'catalog_disk_cache_stub.dart'
    if (dart.library.io) 'catalog_disk_cache_io.dart';
