import 'dart:convert';

import 'package:crm_task_manager/utils/safe_converters.dart';

class Directory {
  final int id;
  final String name;
  final bool? isMain;
  final int? fieldsCount;
  final int? entriesCount;
  final String? createdAt;

  Directory({
    required this.id,
    required this.name,
    this.isMain,
    this.fieldsCount,
    this.entriesCount,
    this.createdAt,
  });

  factory Directory.fromJson(Map<String, dynamic> json) => Directory(
        id: SafeConverters.toInt(json["id"]),
        name: json['name'] is String ? json['name'] : 'Без имени',
        isMain: SafeConverters.toBoolOrNull(json['is_main']),
        fieldsCount: SafeConverters.toIntOrNull(json['fields_count']),
        entriesCount: SafeConverters.toIntOrNull(json['entries_count']),
        createdAt: SafeConverters.toStringOrNull(json['created_at']),
      );

  Map<String, dynamic> toJson() => {
        "id": id,
        "name": name,
        "is_main": isMain,
        "fields_count": fieldsCount,
        "entries_count": entriesCount,
        "created_at": createdAt,
      };

  @override
  String toString() {
    return 'Directory{id: $id, name: $name}';
  }
}

DirectoryDataResponse directoryDataResponseFromJson(String str) => DirectoryDataResponse.fromJson(json.decode(str));

String directoryDataResponseToJson(DirectoryDataResponse data) => json.encode(data.toJson());

class DirectoryDataResponse {
  List<Directory>? result;
  dynamic errors;

  DirectoryDataResponse({
    this.result,
    this.errors,
  });

  factory DirectoryDataResponse.fromJson(Map<String, dynamic> json) {
    return DirectoryDataResponse(
      result: json["result"] != null && json["result"]["data"] != null
          ? List<Directory>.from(
              (json["result"]["data"] as List).map((x) => Directory.fromJson(x)))
          : [],
      errors: json["errors"],
    );
  }

  Map<String, dynamic> toJson() => {
        "result": result == null ? [] : List<dynamic>.from(result!.map((x) => x.toJson())),
        "errors": errors,
      };
}