import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'product_model.dart';

const baseUrl = String.fromEnvironment(
  'BASE_URL',
  defaultValue: 'https://6b239c753f297a0c91525b81.mockapi.io/api/v1',
);
const productResource = 'tbl_items';
const productsPerPage = 10;

final httpClientProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final productRepositoryProvider = Provider<ProductRepository>((ref) {
  return ProductRepository(ref.watch(httpClientProvider));
});

class ProductRepository {
  ProductRepository(this._client);

  final http.Client _client;

  Uri get _collectionUri => Uri.parse('$baseUrl/$productResource');

  Future<ProductPage> getProducts({required int page}) async {
    final response = await _client
        .get(
          _collectionUri.replace(
            queryParameters: {
              'delFlag': 'false',
              'page': '$page',
              'sortBy': 'createdAt',
              'order': 'desc',
              // Fetch one extra record so the client can determine whether a
              // next page exists without relying on response metadata.
              'limit': '${productsPerPage + 1}',
            },
          ),
        )
        .timeout(const Duration(seconds: 20));
    _checkResponse(response);
    final decoded = jsonDecode(response.body);
    if (decoded is! List) {
      throw const FormatException('The API returned an invalid product list.');
    }
    final products = decoded
        .whereType<Map<String, dynamic>>()
        .map(ProductModel.fromJson)
        .where((product) => !product.delFlag)
        .toList();
    final hasNextPage = products.length > productsPerPage;
    return ProductPage(
      page: page,
      products: products.take(productsPerPage).toList(),
      hasNextPage: hasNextPage,
    );
  }

  Future<ProductModel> createProduct(ProductModel product) async {
    final response = await _client
        .post(
          _collectionUri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(product.toJson()),
        )
        .timeout(const Duration(seconds: 20));
    _checkResponse(response);
    return ProductModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<ProductModel> updateProduct(ProductModel product) async {
    final response = await _client
        .put(
          _collectionUri.replace(path: '${_collectionUri.path}/${product.id}'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(product.toJson()),
        )
        .timeout(const Duration(seconds: 20));
    _checkResponse(response);
    return ProductModel.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<void> deleteProduct(ProductModel product) async {
    final deleted = ProductModel(
      id: product.id,
      productName: product.productName,
      productCode: product.productCode,
      stock: product.stock,
      price: product.price,
      createdAt: product.createdAt,
      updatedAt: DateTime.now().toUtc(),
      delFlag: true,
    );
    await updateProduct(deleted);
  }

  void _checkResponse(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ProductApiException(
        response.statusCode,
        'The server returned an error (${response.statusCode}).',
      );
    }
  }
}

class ProductPage {
  const ProductPage({
    required this.page,
    required this.products,
    required this.hasNextPage,
  });

  final int page;
  final List<ProductModel> products;
  final bool hasNextPage;
}

class ProductApiException implements Exception {
  const ProductApiException(this.statusCode, this.message);

  final int statusCode;
  final String message;

  @override
  String toString() => message;
}
