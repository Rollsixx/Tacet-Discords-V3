import 'package:flutter/widgets.dart';
import 'api_client.dart';
import 'repositories.dart';
import 'staff_session.dart';

class AppData {
  AppData(ApiClient api) : _api = api, public = PublicRepository(api), staff = StaffSession(api);
  final ApiClient _api;
  final PublicRepository public;
  final StaffSession staff;
  static AppData? fromOrigin(Uri? origin) => origin == null ? null : AppData(ApiClient(origin:origin));
  void dispose() { staff.dispose(); _api.close(); }
}

class AppDataScope extends InheritedWidget {
  const AppDataScope({super.key, required this.data, required super.child});
  final AppData? data;
  static AppData? of(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<AppDataScope>()?.data;
  @override
  bool updateShouldNotify(AppDataScope oldWidget) => !identical(oldWidget.data,data);
}
