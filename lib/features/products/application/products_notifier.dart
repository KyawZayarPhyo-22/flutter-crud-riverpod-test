import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/product_model.dart';
import '../data/product_repository.dart';

final productsProvider =
    AsyncNotifierProvider<ProductsNotifier, ProductPage>(ProductsNotifier.new);

class ProductsNotifier extends AsyncNotifier<ProductPage> {
  ProductRepository get _repository => ref.read(productRepositoryProvider);

  @override
  Future<ProductPage> build() => _repository.getProducts(page: 1);

  Future<void> goToPage(int page) async {
    if (page < 1 || state.isLoading) return;
    await _fetchPage(page);
  }

  Future<void> saveProduct({
    ProductModel? existing,
    required String productName,
    required String productCode,
    required int stock,
    required double price,
  }) async {
    if (state.isLoading) return;
    final now = DateTime.now().toUtc();
    final product = ProductModel(
      id: existing?.id ?? '',
      productName: productName.trim(),
      productCode: productCode.trim(),
      stock: stock,
      price: price,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
      delFlag: false,
    );

    final currentPage = existing == null ? 1 : (state.value?.page ?? 1);
    await _runWithPreviousData(() async {
      if (existing == null) {
        await _repository.createProduct(product);
      } else {
        await _repository.updateProduct(product);
      }
      return _repository.getProducts(page: currentPage);
    });
  }

  Future<void> removeProduct(ProductModel product) async {
    if (state.isLoading) return;
    final page = state.value?.page ?? 1;
    await _runWithPreviousData(() async {
      await _repository.deleteProduct(product);
      var updatedPage = await _repository.getProducts(page: page);
      if (updatedPage.products.isEmpty && page > 1) {
        updatedPage = await _repository.getProducts(page: page - 1);
      }
      return updatedPage;
    });
  }

  Future<void> reload() async {
    if (state.isLoading) return;
    final page = state.value?.page ?? 1;
    await _fetchPage(page);
  }

  Future<void> _fetchPage(int page) =>
      _runWithPreviousData(() => _repository.getProducts(page: page));

  Future<void> _runWithPreviousData(
    Future<ProductPage> Function() action,
  ) async {
    final previous = state;
    state = const AsyncLoading<ProductPage>().copyWithPrevious(previous);
    try {
      state = AsyncData(await action());
    } catch (error, stackTrace) {
      state = AsyncError<ProductPage>(error, stackTrace).copyWithPrevious(previous);
    }
  }
}
