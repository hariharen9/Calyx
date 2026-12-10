import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';

QueryExecutor openDefaultExecutor() => driftDatabase(
      name: 'calyx',
      native: const DriftNativeOptions(
        shareAcrossIsolates: true,
        databaseDirectory: getApplicationSupportDirectory,
      ),
    );

QueryExecutor memoryExecutor() => NativeDatabase.memory();

QueryExecutor fileExecutor(Object file) => NativeDatabase(file as File);
