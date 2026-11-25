import 'dart:convert';
import 'dart:io';

/// Membaca contoh JSON dari assets/mock (sama dengan contoh di docs/api.md).
dynamic fixture(String name) =>
    jsonDecode(File('assets/mock/$name.json').readAsStringSync());
