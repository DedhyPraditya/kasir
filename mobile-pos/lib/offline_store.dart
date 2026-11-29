import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Penyimpanan lokal untuk mode offline: sesi login, cache menu, antrian
/// order yang belum tersinkron, dan QRIS statis default (fallback offline).
class OfflineStore {
  static const _keyApiToken = 'api_token';
  static const _keyKasirName = 'kasir_name';
  static const _keyProductsCache = 'products_cache';
  static const _keyToppingsCache = 'toppings_cache';
  static const _keyPendingOrders = 'pending_orders';
  static const _keyDefaultQrisImage = 'default_qris_image_path';

  // --- Sesi login ---

  static Future<void> saveSession(String apiToken, String kasirName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyApiToken, apiToken);
    await prefs.setString(_keyKasirName, kasirName);
  }

  static Future<({String apiToken, String kasirName})?> getSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_keyApiToken);
    final name = prefs.getString(_keyKasirName);
    if (token == null || token.isEmpty) return null;
    return (apiToken: token, kasirName: name ?? 'Kasir');
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyApiToken);
    await prefs.remove(_keyKasirName);
  }

  // --- Cache menu (produk & topping) ---

  static Future<void> cacheProducts(List<dynamic> products) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyProductsCache, jsonEncode(products));
  }

  static Future<List<dynamic>> getCachedProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyProductsCache);
    if (raw == null) return [];
    return jsonDecode(raw) as List<dynamic>;
  }

  static Future<void> cacheToppings(List<dynamic> toppings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyToppingsCache, jsonEncode(toppings));
  }

  static Future<List<dynamic>> getCachedToppings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyToppingsCache);
    if (raw == null) return [];
    return jsonDecode(raw) as List<dynamic>;
  }

  // --- Antrian order yang belum tersinkron ---

  static Future<List<Map<String, dynamic>>> getPendingOrders() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyPendingOrders);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.cast<Map<String, dynamic>>();
  }

  static Future<void> addPendingOrder(Map<String, dynamic> order) async {
    final orders = await getPendingOrders();
    orders.add(order);
    await _savePendingOrders(orders);
  }

  static Future<void> removePendingOrder(String invoiceNumber) async {
    final orders = await getPendingOrders();
    orders.removeWhere((o) => o['invoice_number'] == invoiceNumber);
    await _savePendingOrders(orders);
  }

  static Future<void> _savePendingOrders(
    List<Map<String, dynamic>> orders,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPendingOrders, jsonEncode(orders));
  }

  // --- QRIS statis default (dipakai saat offline) ---

  static Future<void> saveDefaultQrisImagePath(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyDefaultQrisImage, path);
  }

  static Future<String?> getDefaultQrisImagePath() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyDefaultQrisImage);
  }

  static const _keyPendingExpenses = 'pending_expenses';
  static const _keyExpensesCache = 'expenses_cache';
  static const _keyOrdersCache = 'orders_cache';
  static const _keyLastSeenChangelog = 'last_seen_changelog_version';

  static final ValueNotifier<bool> hasUnreadChangelog = ValueNotifier<bool>(
    false,
  );

  static Future<void> refreshUnreadChangelog(String latestVersion) async {
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getString(_keyLastSeenChangelog);
    hasUnreadChangelog.value = seen != latestVersion;
  }

  static Future<void> markChangelogSeen(String latestVersion) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLastSeenChangelog, latestVersion);
    hasUnreadChangelog.value = false;
  }

  // --- Antrian pengeluaran offline ---

  static Future<List<Map<String, dynamic>>> getPendingExpenses() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyPendingExpenses);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list.cast<Map<String, dynamic>>();
  }

  static Future<void> addPendingExpense(Map<String, dynamic> expense) async {
    final list = await getPendingExpenses();
    list.add(expense);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPendingExpenses, jsonEncode(list));
  }

  static Future<void> removePendingExpense(String id) async {
    final list = await getPendingExpenses();
    list.removeWhere((e) => e['id'] == id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPendingExpenses, jsonEncode(list));
  }

  // --- Cache pengeluaran hari ini ---

  static Future<void> cacheTodayExpenses(List<dynamic> expenses) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyExpensesCache, jsonEncode(expenses));
  }

  static Future<List<dynamic>> getCachedTodayExpenses() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyExpensesCache);
    if (raw == null) return [];
    return jsonDecode(raw) as List<dynamic>;
  }

  static Future<void> cacheTodayOrders(List<dynamic> orders) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyOrdersCache, jsonEncode(orders));
  }

  static Future<List<dynamic>> getCachedTodayOrders() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyOrdersCache);
    if (raw == null) return [];
    return jsonDecode(raw) as List<dynamic>;
  }

  static Future<void> clearDefaultQrisImage() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyDefaultQrisImage);
  }
}
