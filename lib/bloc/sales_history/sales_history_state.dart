import 'package:equatable/equatable.dart';
import 'package:funderland_indonesia/models/transaction.dart';

abstract class SalesHistoryState extends Equatable {
  const SalesHistoryState();

  @override
  List<Object?> get props => [];
}

class SalesHistoryInitial extends SalesHistoryState {}

class SalesHistoryLoading extends SalesHistoryState {}

class SalesHistoryLoaded extends SalesHistoryState {
  final List<Transaction> transactions;
  final int currentPage;
  final int totalPages;
  final int totalCount;
  final int pageSize;
  final bool hasMore;

  /// ✅ untuk pagination: biar UI bisa show spinner kecil saja
  final bool isLoadingMore;

  final Map<String, int> categoryCounts;

  const SalesHistoryLoaded({
    required this.transactions,
    this.currentPage = 1,
    this.totalPages = 1,
    this.totalCount = 0,
    this.pageSize = 20,
    this.hasMore = false,
    this.isLoadingMore = false,
    this.categoryCounts = const {'tunai': 0, 'non_tunai': 0, 'midtrans': 0},
  });

  SalesHistoryLoaded copyWith({
    List<Transaction>? transactions,
    int? currentPage,
    int? totalPages,
    int? totalCount,
    int? pageSize,
    bool? hasMore,
    bool? isLoadingMore,
    Map<String, int>? categoryCounts,
  }) {
    return SalesHistoryLoaded(
      transactions: transactions ?? this.transactions,
      currentPage: currentPage ?? this.currentPage,
      totalPages: totalPages ?? this.totalPages,
      totalCount: totalCount ?? this.totalCount,
      pageSize: pageSize ?? this.pageSize,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      categoryCounts: categoryCounts ?? this.categoryCounts,
    );
  }

  @override
  List<Object?> get props => [
    transactions,
    currentPage,
    totalPages,
    totalCount,
    pageSize,
    hasMore,
    isLoadingMore,
    categoryCounts,
  ];
}

class SalesDetailLoaded extends SalesHistoryState {
  final Transaction transaction;

  const SalesDetailLoaded({required this.transaction});

  @override
  List<Object?> get props => [transaction];
}

class SalesHistoryError extends SalesHistoryState {
  final String message;

  const SalesHistoryError({required this.message});

  @override
  List<Object?> get props => [message];
}

class PrintSuccess extends SalesHistoryState {
  final String message;

  const PrintSuccess({required this.message});

  @override
  List<Object?> get props => [message];
}

class ShareSuccess extends SalesHistoryState {
  final String message;

  const ShareSuccess({required this.message});

  @override
  List<Object?> get props => [message];
}

class PdfExportSuccess extends SalesHistoryState {
  final String filePath;

  const PdfExportSuccess({required this.filePath});

  @override
  List<Object?> get props => [filePath];
}

class PdfExportError extends SalesHistoryState {
  final String message;

  const PdfExportError({required this.message});

  @override
  List<Object?> get props => [message];
}
