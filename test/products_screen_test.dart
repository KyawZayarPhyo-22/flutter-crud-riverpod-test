import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_crud_test/app.dart';
import 'package:flutter_crud_test/features/products/application/products_notifier.dart';
import 'package:flutter_crud_test/features/products/data/product_model.dart';
import 'package:flutter_crud_test/features/products/data/product_repository.dart';

void main() {
  late FakeProductRepository repository;

  setUp(() {
    repository = FakeProductRepository([
      _product(id: '1', name: 'Desk', code: 'DSK-001'),
    ]);
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(_app(repository));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the product inventory and existing products', (tester) async {
    await pumpApp(tester);

    expect(find.text('Products Inventory'), findsOneWidget);
    expect(find.text('Product List'), findsOneWidget);
    expect(find.text('Product Name'), findsOneWidget);
    expect(find.text('Desk'), findsOneWidget);
    expect(find.text('DSK-001'), findsOneWidget);
  });

  testWidgets('shows a centered indicator while the first fetch is pending', (tester) async {
    final fetch = Completer<void>();
    repository.fetchGate = fetch;
    await tester.pumpWidget(_app(repository));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(const ValueKey('products-loading-overlay')), findsOneWidget);
    expect(find.text('Desk'), findsNothing);

    fetch.complete();
    await tester.pumpAndSettle();
    expect(find.text('Desk'), findsOneWidget);
  });

  testWidgets('keeps the list visible under a blocking overlay during page fetch', (tester) async {
    repository = FakeProductRepository([
      for (var index = 1; index <= 11; index++)
        _product(id: '$index', name: 'Product $index', code: 'P-$index'),
    ]);
    await pumpApp(tester);
    final fetch = Completer<void>();
    repository.fetchGate = fetch;

    final context = tester.element(find.byType(ProductApp));
    final request = ProviderScope.containerOf(context)
        .read(productsProvider.notifier)
        .goToPage(2);
    await tester.pump();

    expect(find.byKey(const ValueKey('products-loading-overlay')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Product 1'), findsOneWidget);
    expect(
      ProviderScope.containerOf(context).read(productsProvider).value?.page,
      1,
    );

    fetch.complete();
    await request;
    await tester.pumpAndSettle();
    expect(find.text('Product 11'), findsOneWidget);
    expect(find.text('Page 2'), findsOneWidget);
  });

  testWidgets('shows a retry banner when refreshing existing data fails', (tester) async {
    await pumpApp(tester);
    repository.nextFetchError = Exception('offline');

    final context = tester.element(find.byType(ProductApp));
    final request = ProviderScope.containerOf(context)
        .read(productsProvider.notifier)
        .reload();
    await request;
    await tester.pumpAndSettle();

    expect(find.text('Desk'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.byKey(const ValueKey('products-loading-overlay')), findsNothing);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('creates a product and shows a success dialog', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byTooltip('Add product'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).at(0), 'Office Chair');
    await tester.enterText(find.byType(TextFormField).at(1), 'CHR-100');
    await tester.enterText(find.byType(TextFormField).at(2), '1,200');
    await tester.enterText(find.byType(TextFormField).at(3), '12500');
    final fetch = Completer<void>();
    repository.fetchGate = fetch;
    await tester.tap(find.widgetWithText(FilledButton, 'Add Product').last);
    await tester.pump();

    expect(find.byKey(const ValueKey('products-loading-overlay')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Desk'), findsOneWidget);
    expect(repository.createdProduct?.productName, 'Office Chair');

    fetch.complete();
    await tester.pumpAndSettle();

    expect(repository.createdProduct?.productName, 'Office Chair');
    expect(repository.createdProduct?.stock, 1200);
    expect(repository.createdProduct?.price, 12500);
    expect(find.text('Product added'), findsOneWidget);
    expect(find.text('Office Chair was added successfully.'), findsOneWidget);
  });

  testWidgets('confirms deletion before removing a product', (tester) async {
    await pumpApp(tester);
    await _scrollTableToActions(tester);

    await tester.tap(find.byTooltip('Delete product'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm deletion'), findsOneWidget);
    expect(repository.deletedIds, isEmpty);

    final fetch = Completer<void>();
    repository.fetchGate = fetch;
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pump();

    expect(find.byKey(const ValueKey('products-loading-overlay')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Desk'), findsOneWidget);
    expect(repository.deletedIds, contains('1'));

    fetch.complete();
    await tester.pumpAndSettle();

    expect(repository.deletedIds, contains('1'));
    expect(find.text('Product deleted'), findsOneWidget);
  });

  testWidgets('keeps the list visible under an overlay while editing', (tester) async {
    await pumpApp(tester);
    await _scrollTableToActions(tester);
    await tester.tap(find.byTooltip('Edit product'));
    await tester.pumpAndSettle();
    final editFields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(editFields.first, 'Updated Desk');

    final fetch = Completer<void>();
    repository.fetchGate = fetch;
    await tester.tap(find.widgetWithText(FilledButton, 'Save Changes'));
    await tester.pump();

    expect(find.byKey(const ValueKey('products-loading-overlay')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Desk'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(DataTable),
        matching: find.text('Updated Desk'),
      ),
      findsNothing,
    );

    fetch.complete();
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(DataTable),
        matching: find.text('Updated Desk'),
      ),
      findsOneWidget,
    );
    expect(find.text('Product updated'), findsOneWidget);
  });
}
Future<void> _scrollTableToActions(WidgetTester tester) async {
  await tester.drag(find.byType(DataTable), const Offset(-900, 0));
  await tester.pumpAndSettle();
}

Widget _app(FakeProductRepository repository) => ProviderScope(
  overrides: [productRepositoryProvider.overrideWith((ref) => repository)],
  child: const ProductApp(),
);

ProductModel _product({
  required String id,
  required String name,
  required String code,
  int stock = 10,
  double price = 1000,
}) {
  final now = DateTime.utc(2026, 1, 1);
  return ProductModel(
    id: id,
    productName: name,
    productCode: code,
    stock: stock,
    price: price,
    createdAt: now,
    updatedAt: now,
    delFlag: false,
  );
}

class FakeProductRepository implements ProductRepository {
  FakeProductRepository(this._products);

  final List<ProductModel> _products;
  final List<String> deletedIds = [];
  ProductModel? createdProduct;
  Completer<void>? fetchGate;
  Object? nextFetchError;
  var _nextId = 2;

  @override
  Future<ProductPage> getProducts({required int page}) async {
    final gate = fetchGate;
    fetchGate = null;
    if (gate != null) await gate.future;
    final fetchError = nextFetchError;
    nextFetchError = null;
    if (fetchError != null) throw fetchError;
    final activeProducts = _products.where((product) => !product.delFlag).toList();
    final start = (page - 1) * 10;
    return ProductPage(
      page: page,
      products: activeProducts.skip(start).take(10).toList(),
      hasNextPage: activeProducts.length > page * 10,
    );
  }

  @override
  Future<ProductModel> createProduct(ProductModel product) async {
    createdProduct = _product(
      id: '${_nextId++}',
      name: product.productName,
      code: product.productCode,
      stock: product.stock,
      price: product.price,
    );
    _products.add(createdProduct!);
    return createdProduct!;
  }

  @override
  Future<ProductModel> updateProduct(ProductModel product) async {
    final index = _products.indexWhere((item) => item.id == product.id);
    if (index >= 0) _products[index] = product;
    return product;
  }

  @override
  Future<void> deleteProduct(ProductModel product) async {
    deletedIds.add(product.id);
    final index = _products.indexWhere((item) => item.id == product.id);
    if (index >= 0) {
      final current = _products[index];
      _products[index] = ProductModel(
        id: current.id,
        productName: current.productName,
        productCode: current.productCode,
        stock: current.stock,
        price: current.price,
        createdAt: current.createdAt,
        updatedAt: current.updatedAt,
        delFlag: true,
      );
    }
  }
}
