import 'package:flutter/foundation.dart';

import 'db.dart';

/// Fila comum, sem placar. Vale enquanto o app estiver aberto.
final songQueue = ValueNotifier<List<DbRow>>([]);

void enqueueSong(DbRow video) => songQueue.value = [...songQueue.value, video];

void removeFromQueue(int index) => songQueue.value = [...songQueue.value]..removeAt(index);
