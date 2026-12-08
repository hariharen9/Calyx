import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

/// A fresh v4 row id.
String newId() => _uuid.v4();

/// Deterministic v5 id (demo data and goldens).
String stableId(String name) => _uuid.v5(Namespace.url.value, 'calyx:$name');
