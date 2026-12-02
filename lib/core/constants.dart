import 'package:flutter/material.dart';

class Category {
  const Category(this.name, this.icon);
  final String name;
  final IconData icon;
}

const List<Category> kCategories = [
  Category('Travel', Icons.flight_takeoff_rounded),
  Category('Fashion', Icons.checkroom_rounded),
  Category('Food', Icons.restaurant_rounded),
  Category('Art', Icons.palette_rounded),
  Category('Photography', Icons.photo_camera_rounded),
  Category('Nature', Icons.park_rounded),
  Category('Interior Design', Icons.chair_rounded),
];

final List<String> kCategoryNames = kCategories.map((c) => c.name).toList();
