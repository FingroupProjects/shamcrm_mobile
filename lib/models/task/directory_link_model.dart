import 'dart:convert';
import 'package:crm_task_manager/models/task/directory_model.dart';
import 'package:crm_task_manager/utils/safe_converters.dart';

class DirectoryLink {
  final int id;
  final Directory directory;

  DirectoryLink({
    required this.id,
    required this.directory,
  });

  factory DirectoryLink.fromJson(Map<String, dynamic> json) => DirectoryLink(
        id: SafeConverters.toInt(json['id']),
        directory: Directory.fromJson(json['directory']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'directory': directory.toJson(),
      };
}

class DirectoryLinkResponse {
  final List<DirectoryLink>? data;

  DirectoryLinkResponse({
    this.data,
  });

  factory DirectoryLinkResponse.fromJson(Map<String, dynamic> json) {
    final rawData = json['data'];
    // Связь с удалённым справочником приходит с directory: null — её пропускаем,
    // иначе падает весь список.
    return DirectoryLinkResponse(
      data: rawData is List
          ? rawData
              .whereType<Map<String, dynamic>>()
              .where((x) => x['directory'] is Map<String, dynamic>)
              .map(DirectoryLink.fromJson)
              .toList()
          : [],
    );
  }

  Map<String, dynamic> toJson() => {
        'data': data == null
            ? []
            : List<dynamic>.from(data!.map((x) => x.toJson())),
      };
}

DirectoryLinkResponse directoryLinkResponseFromJson(String str) =>
    DirectoryLinkResponse.fromJson(json.decode(str));

String directoryLinkResponseToJson(DirectoryLinkResponse data) =>
    json.encode(data.toJson());
