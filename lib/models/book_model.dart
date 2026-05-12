class BookModel {
  String path;
  String name;
  int lastCfi;

  BookModel({required this.path, required this.name, this.lastCfi = 0});

  Map<String, dynamic> toJson() =>
      {'path': path, 'name': name, 'lastCfi': lastCfi};
  factory BookModel.fromJson(Map<String, dynamic> json) => BookModel(
      path: json['path'], name: json['name'], lastCfi: json['lastCfi'] ?? 0);
}
