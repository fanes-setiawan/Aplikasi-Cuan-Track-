import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

abstract class AnalyticsState extends Equatable {
  const AnalyticsState();

  @override
  List<Object?> get props => [];
}

class AnalyticsInitial extends AnalyticsState {}

class AnalyticsLoading extends AnalyticsState {}

class CategoryExpenseData extends Equatable {
  final String categoryName;
  final double amount;
  final double percentage;
  final Color color;

  const CategoryExpenseData({
    required this.categoryName,
    required this.amount,
    required this.percentage,
    required this.color,
  });

  @override
  List<Object?> get props => [categoryName, amount, percentage, color];
}

class MonthlyTrendPoint extends Equatable {
  final DateTime month;
  final double expense;
  final double income;

  const MonthlyTrendPoint({
    required this.month,
    required this.expense,
    required this.income,
  });

  @override
  List<Object?> get props => [month, expense, income];
}

class AnalyticsLoaded extends AnalyticsState {
  final List<CategoryExpenseData> expenses;
  final double totalExpense;
  final List<CategoryExpenseData> incomes;
  final double totalIncome;
  final List<MonthlyTrendPoint> sixMonthTrends;
  final double previousMonthExpense;
  final double previousMonthIncome;
  final DateTime currentMonth;

  const AnalyticsLoaded({
    required this.expenses,
    required this.totalExpense,
    required this.currentMonth,
    this.incomes = const [],
    this.totalIncome = 0,
    this.sixMonthTrends = const [],
    this.previousMonthExpense = 0,
    this.previousMonthIncome = 0,
  });

  double get netCashflow => totalIncome - totalExpense;

  /// Returns percentage change vs previous month, or null if prior month is 0.
  double? get expenseChangePercent {
    if (previousMonthExpense <= 0) return null;
    return ((totalExpense - previousMonthExpense) / previousMonthExpense) * 100;
  }

  /// Returns percentage change vs previous month, or null if prior month is 0.
  double? get incomeChangePercent {
    if (previousMonthIncome <= 0) return null;
    return ((totalIncome - previousMonthIncome) / previousMonthIncome) * 100;
  }

  @override
  List<Object?> get props => [
    expenses,
    totalExpense,
    incomes,
    totalIncome,
    sixMonthTrends,
    previousMonthExpense,
    previousMonthIncome,
    currentMonth,
  ];
}

class AnalyticsError extends AnalyticsState {
  final String message;

  const AnalyticsError(this.message);

  @override
  List<Object?> get props => [message];
}
