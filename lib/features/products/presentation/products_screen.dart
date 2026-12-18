import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_crud_test/shared/app_dialogs.dart';
import 'package:flutter_crud_test/shared/app_messages.dart';
import 'package:flutter_crud_test/shared/formatters.dart';

import '../application/products_notifier.dart';
import '../data/product_model.dart';
import '../data/product_repository.dart';

class ProductsScreen extends ConsumerWidget {
  const ProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final productsAsync = ref.watch(productsProvider);
    final productPage = productsAsync.value;
    final hasBlockingError = productsAsync.hasError && !productsAsync.hasValue;
    final isBusy = productsAsync.isLoading;

    return Stack(
      fit: StackFit.expand,
      children: [
        Scaffold(
          appBar: AppBar(title: const Text('Products Inventory')),
          body: hasBlockingError
              ? _ErrorView(
                  message: _errorMessage(productsAsync.error!),
                  onRetry: () => ref.read(productsProvider.notifier).reload(),
                )
              : productPage == null
                  ? const SizedBox.expand()
                  : _ProductListBody(
                      productPage: productPage,
                      isBusy: isBusy,
                      loadError: productsAsync.hasError
                          ? _errorMessage(productsAsync.error!)
                          : null,
                      onRetry: () => ref.read(productsProvider.notifier).reload(),
                      onRefresh: () => ref.read(productsProvider.notifier).reload(),
                      onAdd: () => _showProductForm(context, ref),
                      onEdit: (product) => _showProductForm(context, ref, product),
                      onDelete: (product) => _confirmDelete(context, ref, product),
                      onPage: (page) => ref.read(productsProvider.notifier).goToPage(page),
                    ),
        ),
        if (isBusy) ...[
          Positioned.fill(
            child: ModalBarrier(
              key: const ValueKey('products-loading-overlay'),
              dismissible: false,
              color: Colors.black.withOpacity(0.35),
            ),
          ),
          const Center(child: CircularProgressIndicator()),
        ],
      ],
    );
  }

  Future<void> _showProductForm(
    BuildContext context,
    WidgetRef ref, [
    ProductModel? product,
  ]) async {
    final result = await showDialog<_ProductFormResult>(
      context: context,
      builder: (_) => _ProductFormDialog(product: product),
    );
    if (result == null || !context.mounted) return;

    try {
      await ref.read(productsProvider.notifier).saveProduct(
        existing: product,
        productName: result.productName,
        productCode: result.productCode,
        stock: result.stock,
        price: result.price,
      );
      if (!context.mounted) return;
      final error = ref.read(productsProvider).error;
      if (error != null) {
        showAppMessage(context, _errorMessage(error), isError: true);
      } else if (product == null) {
        await showSuccessDialog(
          context,
          title: 'Product added',
          message: '${result.productName} was added successfully.',
        );
      } else {
        await showSuccessDialog(
          context,
          title: 'Product updated',
          message: '${result.productName} was updated successfully.',
        );
      }
    } catch (error) {
      if (context.mounted) showAppMessage(context, _errorMessage(error), isError: true);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    ProductModel product,
  ) async {
    final confirmed = await showConfirmationDialog(
      context,
      title: 'Confirm deletion',
      message: 'Are you sure you want to delete “${product.productName}”?',
      confirmLabel: 'Delete',
    );
    if (confirmed != true || !context.mounted) return;

    await ref.read(productsProvider.notifier).removeProduct(product);
    if (!context.mounted) return;
    final error = ref.read(productsProvider).error;
    if (error != null) {
      showAppMessage(context, _errorMessage(error), isError: true);
    } else {
      await showSuccessDialog(
        context,
        title: 'Product deleted',
        message: '${product.productName} was deleted successfully.',
      );
    }
  }

  static String _errorMessage(Object error) {
    if (error is ProductApiException) return error.message;
    if (error is FormatException) return error.message;
    return 'Unable to load products. Check your internet connection and API, then try again.';
  }
}

class _ProductListBody extends StatelessWidget {
  const _ProductListBody({
    required this.productPage,
    required this.isBusy,
    required this.loadError,
    required this.onRetry,
    required this.onRefresh,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onPage,
  });

  final ProductPage productPage;
  final bool isBusy;
  final String? loadError;
  final VoidCallback onRetry;
  final Future<void> Function() onRefresh;
  final VoidCallback onAdd;
  final ValueChanged<ProductModel> onEdit;
  final ValueChanged<ProductModel> onDelete;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (loadError != null)
          MaterialBanner(
            content: Text(loadError!),
            actions: [TextButton(onPressed: onRetry, child: const Text('Try again'))],
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: onRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              children: [
                Row(
                  children: [
                    IconButton.filled(
                      tooltip: 'Add product',
                      onPressed: isBusy ? null : onAdd,
                      icon: const Icon(Icons.add),
                    ),
                    const SizedBox(width: 8),
                    Text('Product List', style: Theme.of(context).textTheme.titleLarge),
                  ],
                ),
                const SizedBox(height: 12),
                if (productPage.products.isEmpty)
                  const SizedBox(height: 260, child: _EmptyView())
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      const minimumTableWidth = 1500.0;
                      final tableWidth = constraints.maxWidth < minimumTableWidth
                          ? minimumTableWidth
                          : constraints.maxWidth;

                      return Card(
                        clipBehavior: Clip.antiAlias,
                        child: _HorizontalTableScroll(
                          minWidth: tableWidth,
                          child: DataTable(
                            columnSpacing: 24,
                            headingRowColor: WidgetStatePropertyAll(
                              Theme.of(context).colorScheme.surfaceContainerHighest,
                            ),
                            columns: [
                              DataColumn(label: const Text('No.'), columnWidth: const FixedColumnWidth(70)),
                              DataColumn(label: const Text('Product Name'), columnWidth: const FixedColumnWidth(200)),
                              DataColumn(label: const Text('Product Code'), columnWidth: const FixedColumnWidth(170)),
                              DataColumn(label: const Text('Stock'), numeric: true, columnWidth: const FixedColumnWidth(110)),
                              DataColumn(label: const Text('Price'), numeric: true, columnWidth: const FixedColumnWidth(180)),
                              DataColumn(label: const Text('Created At'), columnWidth: const FixedColumnWidth(210)),
                              DataColumn(label: const Text('Updated At'), columnWidth: const FixedColumnWidth(210)),
                              DataColumn(label: const Text('Actions'), columnWidth: const FixedColumnWidth(130)),
                            ],
                            rows: [
                              for (var index = 0; index < productPage.products.length; index++)
                                _productRow(
                                  context,
                                  productPage.products[index],
                                  ((productPage.page - 1) * productsPerPage) + index + 1,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: !isBusy && productPage.page > 1
                          ? () => onPage(productPage.page - 1)
                          : null,
                      icon: const Icon(Icons.chevron_left),
                      label: const Text('Previous'),
                    ),
                    const SizedBox(width: 16),
                    Text('Page ${productPage.page}'),
                    const SizedBox(width: 16),
                    OutlinedButton.icon(
                      onPressed: !isBusy && productPage.hasNextPage
                          ? () => onPage(productPage.page + 1)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                      label: const Text('Next'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  DataRow _productRow(
    BuildContext context,
    ProductModel product,
    int rowNumber,
  ) {
    return DataRow(
      cells: [
        DataCell(Text('$rowNumber')),
        DataCell(Text(product.productName, maxLines: 1, overflow: TextOverflow.ellipsis)),
        DataCell(Text(product.productCode, maxLines: 1, overflow: TextOverflow.ellipsis)),
        DataCell(Text(formatThousands(product.stock.toString()))),
        DataCell(Text(formatPrice(product.price), maxLines: 1, softWrap: false)),
        DataCell(Text(formatDateTime(product.createdAt))),
        DataCell(Text(formatDateTime(product.updatedAt))),
        DataCell(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Edit product',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                onPressed: isBusy ? null : () => onEdit(product),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Delete product',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(width: 40, height: 40),
                onPressed: isBusy ? null : () => onDelete(product),
                color: Theme.of(context).colorScheme.error,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/*
 * Original CRUD dialogs and table scroll helpers remain below.
 */

class _HorizontalTableScroll extends StatefulWidget {
  const _HorizontalTableScroll({required this.minWidth, required this.child});

  final double minWidth;
  final Widget child;

  @override
  State<_HorizontalTableScroll> createState() => _HorizontalTableScrollState();
}

class _HorizontalTableScrollState extends State<_HorizontalTableScroll> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: _controller,
      thumbVisibility: true,
      notificationPredicate: (notification) =>
          notification.metrics.axis == Axis.horizontal,
      child: SingleChildScrollView(
        controller: _controller,
        scrollDirection: Axis.horizontal,
        child: SizedBox(width: widget.minWidth, child: widget.child),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.inventory_2_outlined, size: 54, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 12),
          Text('No products yet', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          const Text('Select the + button above to add your first product.'),
        ],
      ),
    ),
  );
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 48),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}

class _ProductFormResult {
  const _ProductFormResult({
    required this.productName,
    required this.productCode,
    required this.stock,
    required this.price,
  });

  final String productName;
  final String productCode;
  final int stock;
  final double price;
}

class _ProductFormDialog extends StatefulWidget {
  const _ProductFormDialog({this.product});

  final ProductModel? product;

  @override
  State<_ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<_ProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _codeController;
  late final TextEditingController _stockController;
  late final TextEditingController _priceController;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _nameController = TextEditingController(text: product?.productName ?? '');
    _codeController = TextEditingController(text: product?.productCode ?? '');
    _stockController = TextEditingController(
      text: formatThousands(product?.stock.toString() ?? '0'),
    );
    _priceController = TextEditingController(
      text: formatThousands(product?.price.toString() ?? '0', decimal: true),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _stockController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.product != null;
    return AlertDialog(
      title: Text(isEditing ? 'Edit Product' : 'Add Product'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _textField(_nameController, 'Product Name', required: true),
              const SizedBox(height: 12),
              _textField(_codeController, 'Product Code', required: true),
              const SizedBox(height: 12),
              _textField(_stockController, 'Stock', numeric: true),
              const SizedBox(height: 12),
              _textField(_priceController, 'Price', numeric: true, decimal: true),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: _submit,
          child: Text(isEditing ? 'Save Changes' : 'Add Product'),
        ),
      ],
    );
  }

  Widget _textField(
    TextEditingController controller,
    String label, {
    bool required = false,
    bool numeric = false,
    bool decimal = false,
  }) {
    return TextFormField(
      controller: controller,
      inputFormatters: numeric
          ? [ThousandsSeparatorInputFormatter(decimal: decimal)]
          : null,
      keyboardType: numeric
          ? TextInputType.numberWithOptions(decimal: decimal)
          : TextInputType.text,
      decoration: InputDecoration(labelText: label),
      validator: (value) {
        final text = (value ?? '').replaceAll(',', '').trim();
        if (required && text.isEmpty) return 'Enter $label.';
        if (numeric && text.isNotEmpty) {
          final number = decimal ? double.tryParse(text) : int.tryParse(text);
          if (number == null) return 'Enter a valid number.';
          if (number < 0) return 'Value cannot be less than zero.';
        }
        return null;
      },
    );
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _ProductFormResult(
        productName: _nameController.text.trim(),
        productCode: _codeController.text.trim(),
        stock: int.tryParse(_stockController.text.replaceAll(',', '').trim()) ?? 0,
        price: double.tryParse(_priceController.text.replaceAll(',', '').trim()) ?? 0,
      ),
    );
  }
}
