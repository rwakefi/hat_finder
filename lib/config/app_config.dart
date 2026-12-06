class AppConfig {
  static const shopifyStoreDomain = 'raftermhatco.myshopify.com';
  static const publicStoreUrl = 'https://moonridgecompany.com';
  static const hatFinderUrl = 'https://hatfinder.moonridgecompany.com';
  static const hatFinderEmbedUrl = '$hatFinderUrl/?embed=1';
  static const storefrontApiToken = '0eb766e2857fd651ebbbd51d00404ea2';

  /// Shopify retires API versions about a year after release. Bump this once
  /// or twice a year: https://shopify.dev/docs/api/usage/versioning
  static const shopifyApiVersion = '2026-10';
  static const storefrontApiUrl =
      'https://$shopifyStoreDomain/api/$shopifyApiVersion/graphql.json';

  /// Railway backend — serves Shopify admin metafield validation lists.
  static const hatFinderApiBaseUrl = String.fromEnvironment(
    'HAT_FINDER_API_BASE_URL',
    defaultValue: 'https://hatfinder-production.up.railway.app',
  );
}
