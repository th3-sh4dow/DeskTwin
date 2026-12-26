// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $NotesTable extends Notes with TableInfo<$NotesTable, Note> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _deletedMeta = const VerificationMeta(
    'deleted',
  );
  @override
  late final GeneratedColumn<bool> deleted = GeneratedColumn<bool>(
    'deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _hlcMeta = const VerificationMeta('hlc');
  @override
  late final GeneratedColumn<String> hlc = GeneratedColumn<String>(
    'hlc',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originDeviceIdMeta = const VerificationMeta(
    'originDeviceId',
  );
  @override
  late final GeneratedColumn<String> originDeviceId = GeneratedColumn<String>(
    'origin_device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _conflictOfIdMeta = const VerificationMeta(
    'conflictOfId',
  );
  @override
  late final GeneratedColumn<String> conflictOfId = GeneratedColumn<String>(
    'conflict_of_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    body,
    deleted,
    hlc,
    updatedAtMs,
    originDeviceId,
    conflictOfId,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<Note> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    }
    if (data.containsKey('deleted')) {
      context.handle(
        _deletedMeta,
        deleted.isAcceptableOrUnknown(data['deleted']!, _deletedMeta),
      );
    }
    if (data.containsKey('hlc')) {
      context.handle(
        _hlcMeta,
        hlc.isAcceptableOrUnknown(data['hlc']!, _hlcMeta),
      );
    } else if (isInserting) {
      context.missing(_hlcMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    if (data.containsKey('origin_device_id')) {
      context.handle(
        _originDeviceIdMeta,
        originDeviceId.isAcceptableOrUnknown(
          data['origin_device_id']!,
          _originDeviceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originDeviceIdMeta);
    }
    if (data.containsKey('conflict_of_id')) {
      context.handle(
        _conflictOfIdMeta,
        conflictOfId.isAcceptableOrUnknown(
          data['conflict_of_id']!,
          _conflictOfIdMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Note map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Note(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      deleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}deleted'],
      )!,
      hlc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
      originDeviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin_device_id'],
      )!,
      conflictOfId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conflict_of_id'],
      ),
    );
  }

  @override
  $NotesTable createAlias(String alias) {
    return $NotesTable(attachedDatabase, alias);
  }
}

class Note extends DataClass implements Insertable<Note> {
  final String id;
  final String title;
  final String body;
  final bool deleted;
  final String hlc;
  final int updatedAtMs;
  final String originDeviceId;

  /// When non-null, marks this row as a preserved conflict copy of another note.
  final String? conflictOfId;
  const Note({
    required this.id,
    required this.title,
    required this.body,
    required this.deleted,
    required this.hlc,
    required this.updatedAtMs,
    required this.originDeviceId,
    this.conflictOfId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['body'] = Variable<String>(body);
    map['deleted'] = Variable<bool>(deleted);
    map['hlc'] = Variable<String>(hlc);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    map['origin_device_id'] = Variable<String>(originDeviceId);
    if (!nullToAbsent || conflictOfId != null) {
      map['conflict_of_id'] = Variable<String>(conflictOfId);
    }
    return map;
  }

  NotesCompanion toCompanion(bool nullToAbsent) {
    return NotesCompanion(
      id: Value(id),
      title: Value(title),
      body: Value(body),
      deleted: Value(deleted),
      hlc: Value(hlc),
      updatedAtMs: Value(updatedAtMs),
      originDeviceId: Value(originDeviceId),
      conflictOfId: conflictOfId == null && nullToAbsent
          ? const Value.absent()
          : Value(conflictOfId),
    );
  }

  factory Note.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Note(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      body: serializer.fromJson<String>(json['body']),
      deleted: serializer.fromJson<bool>(json['deleted']),
      hlc: serializer.fromJson<String>(json['hlc']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
      originDeviceId: serializer.fromJson<String>(json['originDeviceId']),
      conflictOfId: serializer.fromJson<String?>(json['conflictOfId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'body': serializer.toJson<String>(body),
      'deleted': serializer.toJson<bool>(deleted),
      'hlc': serializer.toJson<String>(hlc),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
      'originDeviceId': serializer.toJson<String>(originDeviceId),
      'conflictOfId': serializer.toJson<String?>(conflictOfId),
    };
  }

  Note copyWith({
    String? id,
    String? title,
    String? body,
    bool? deleted,
    String? hlc,
    int? updatedAtMs,
    String? originDeviceId,
    Value<String?> conflictOfId = const Value.absent(),
  }) => Note(
    id: id ?? this.id,
    title: title ?? this.title,
    body: body ?? this.body,
    deleted: deleted ?? this.deleted,
    hlc: hlc ?? this.hlc,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    originDeviceId: originDeviceId ?? this.originDeviceId,
    conflictOfId: conflictOfId.present ? conflictOfId.value : this.conflictOfId,
  );
  Note copyWithCompanion(NotesCompanion data) {
    return Note(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      body: data.body.present ? data.body.value : this.body,
      deleted: data.deleted.present ? data.deleted.value : this.deleted,
      hlc: data.hlc.present ? data.hlc.value : this.hlc,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
      originDeviceId: data.originDeviceId.present
          ? data.originDeviceId.value
          : this.originDeviceId,
      conflictOfId: data.conflictOfId.present
          ? data.conflictOfId.value
          : this.conflictOfId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Note(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('deleted: $deleted, ')
          ..write('hlc: $hlc, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('originDeviceId: $originDeviceId, ')
          ..write('conflictOfId: $conflictOfId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    body,
    deleted,
    hlc,
    updatedAtMs,
    originDeviceId,
    conflictOfId,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Note &&
          other.id == this.id &&
          other.title == this.title &&
          other.body == this.body &&
          other.deleted == this.deleted &&
          other.hlc == this.hlc &&
          other.updatedAtMs == this.updatedAtMs &&
          other.originDeviceId == this.originDeviceId &&
          other.conflictOfId == this.conflictOfId);
}

class NotesCompanion extends UpdateCompanion<Note> {
  final Value<String> id;
  final Value<String> title;
  final Value<String> body;
  final Value<bool> deleted;
  final Value<String> hlc;
  final Value<int> updatedAtMs;
  final Value<String> originDeviceId;
  final Value<String?> conflictOfId;
  final Value<int> rowid;
  const NotesCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.deleted = const Value.absent(),
    this.hlc = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.originDeviceId = const Value.absent(),
    this.conflictOfId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NotesCompanion.insert({
    required String id,
    this.title = const Value.absent(),
    this.body = const Value.absent(),
    this.deleted = const Value.absent(),
    required String hlc,
    required int updatedAtMs,
    required String originDeviceId,
    this.conflictOfId = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       hlc = Value(hlc),
       updatedAtMs = Value(updatedAtMs),
       originDeviceId = Value(originDeviceId);
  static Insertable<Note> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<String>? body,
    Expression<bool>? deleted,
    Expression<String>? hlc,
    Expression<int>? updatedAtMs,
    Expression<String>? originDeviceId,
    Expression<String>? conflictOfId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (body != null) 'body': body,
      if (deleted != null) 'deleted': deleted,
      if (hlc != null) 'hlc': hlc,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (originDeviceId != null) 'origin_device_id': originDeviceId,
      if (conflictOfId != null) 'conflict_of_id': conflictOfId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NotesCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<String>? body,
    Value<bool>? deleted,
    Value<String>? hlc,
    Value<int>? updatedAtMs,
    Value<String>? originDeviceId,
    Value<String?>? conflictOfId,
    Value<int>? rowid,
  }) {
    return NotesCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      deleted: deleted ?? this.deleted,
      hlc: hlc ?? this.hlc,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      originDeviceId: originDeviceId ?? this.originDeviceId,
      conflictOfId: conflictOfId ?? this.conflictOfId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (deleted.present) {
      map['deleted'] = Variable<bool>(deleted.value);
    }
    if (hlc.present) {
      map['hlc'] = Variable<String>(hlc.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (originDeviceId.present) {
      map['origin_device_id'] = Variable<String>(originDeviceId.value);
    }
    if (conflictOfId.present) {
      map['conflict_of_id'] = Variable<String>(conflictOfId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotesCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('body: $body, ')
          ..write('deleted: $deleted, ')
          ..write('hlc: $hlc, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('originDeviceId: $originDeviceId, ')
          ..write('conflictOfId: $conflictOfId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncOpsTable extends SyncOps with TableInfo<$SyncOpsTable, SyncOp> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncOpsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _opIdMeta = const VerificationMeta('opId');
  @override
  late final GeneratedColumn<String> opId = GeneratedColumn<String>(
    'op_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originDeviceIdMeta = const VerificationMeta(
    'originDeviceId',
  );
  @override
  late final GeneratedColumn<String> originDeviceId = GeneratedColumn<String>(
    'origin_device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seqMeta = const VerificationMeta('seq');
  @override
  late final GeneratedColumn<int> seq = GeneratedColumn<int>(
    'seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityTypeMeta = const VerificationMeta(
    'entityType',
  );
  @override
  late final GeneratedColumn<String> entityType = GeneratedColumn<String>(
    'entity_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityIdMeta = const VerificationMeta(
    'entityId',
  );
  @override
  late final GeneratedColumn<String> entityId = GeneratedColumn<String>(
    'entity_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _actionMeta = const VerificationMeta('action');
  @override
  late final GeneratedColumn<String> action = GeneratedColumn<String>(
    'action',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hlcMeta = const VerificationMeta('hlc');
  @override
  late final GeneratedColumn<String> hlc = GeneratedColumn<String>(
    'hlc',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    opId,
    originDeviceId,
    seq,
    entityType,
    entityId,
    action,
    hlc,
    payloadJson,
    createdAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_ops';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncOp> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('op_id')) {
      context.handle(
        _opIdMeta,
        opId.isAcceptableOrUnknown(data['op_id']!, _opIdMeta),
      );
    } else if (isInserting) {
      context.missing(_opIdMeta);
    }
    if (data.containsKey('origin_device_id')) {
      context.handle(
        _originDeviceIdMeta,
        originDeviceId.isAcceptableOrUnknown(
          data['origin_device_id']!,
          _originDeviceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_originDeviceIdMeta);
    }
    if (data.containsKey('seq')) {
      context.handle(
        _seqMeta,
        seq.isAcceptableOrUnknown(data['seq']!, _seqMeta),
      );
    } else if (isInserting) {
      context.missing(_seqMeta);
    }
    if (data.containsKey('entity_type')) {
      context.handle(
        _entityTypeMeta,
        entityType.isAcceptableOrUnknown(data['entity_type']!, _entityTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_entityTypeMeta);
    }
    if (data.containsKey('entity_id')) {
      context.handle(
        _entityIdMeta,
        entityId.isAcceptableOrUnknown(data['entity_id']!, _entityIdMeta),
      );
    } else if (isInserting) {
      context.missing(_entityIdMeta);
    }
    if (data.containsKey('action')) {
      context.handle(
        _actionMeta,
        action.isAcceptableOrUnknown(data['action']!, _actionMeta),
      );
    } else if (isInserting) {
      context.missing(_actionMeta);
    }
    if (data.containsKey('hlc')) {
      context.handle(
        _hlcMeta,
        hlc.isAcceptableOrUnknown(data['hlc']!, _hlcMeta),
      );
    } else if (isInserting) {
      context.missing(_hlcMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {opId};
  @override
  SyncOp map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncOp(
      opId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}op_id'],
      )!,
      originDeviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin_device_id'],
      )!,
      seq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq'],
      )!,
      entityType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_type'],
      )!,
      entityId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_id'],
      )!,
      action: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}action'],
      )!,
      hlc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hlc'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
    );
  }

  @override
  $SyncOpsTable createAlias(String alias) {
    return $SyncOpsTable(attachedDatabase, alias);
  }
}

class SyncOp extends DataClass implements Insertable<SyncOp> {
  final String opId;
  final String originDeviceId;
  final int seq;
  final String entityType;
  final String entityId;
  final String action;
  final String hlc;
  final String payloadJson;
  final int createdAtMs;
  const SyncOp({
    required this.opId,
    required this.originDeviceId,
    required this.seq,
    required this.entityType,
    required this.entityId,
    required this.action,
    required this.hlc,
    required this.payloadJson,
    required this.createdAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['op_id'] = Variable<String>(opId);
    map['origin_device_id'] = Variable<String>(originDeviceId);
    map['seq'] = Variable<int>(seq);
    map['entity_type'] = Variable<String>(entityType);
    map['entity_id'] = Variable<String>(entityId);
    map['action'] = Variable<String>(action);
    map['hlc'] = Variable<String>(hlc);
    map['payload_json'] = Variable<String>(payloadJson);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    return map;
  }

  SyncOpsCompanion toCompanion(bool nullToAbsent) {
    return SyncOpsCompanion(
      opId: Value(opId),
      originDeviceId: Value(originDeviceId),
      seq: Value(seq),
      entityType: Value(entityType),
      entityId: Value(entityId),
      action: Value(action),
      hlc: Value(hlc),
      payloadJson: Value(payloadJson),
      createdAtMs: Value(createdAtMs),
    );
  }

  factory SyncOp.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncOp(
      opId: serializer.fromJson<String>(json['opId']),
      originDeviceId: serializer.fromJson<String>(json['originDeviceId']),
      seq: serializer.fromJson<int>(json['seq']),
      entityType: serializer.fromJson<String>(json['entityType']),
      entityId: serializer.fromJson<String>(json['entityId']),
      action: serializer.fromJson<String>(json['action']),
      hlc: serializer.fromJson<String>(json['hlc']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'opId': serializer.toJson<String>(opId),
      'originDeviceId': serializer.toJson<String>(originDeviceId),
      'seq': serializer.toJson<int>(seq),
      'entityType': serializer.toJson<String>(entityType),
      'entityId': serializer.toJson<String>(entityId),
      'action': serializer.toJson<String>(action),
      'hlc': serializer.toJson<String>(hlc),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
    };
  }

  SyncOp copyWith({
    String? opId,
    String? originDeviceId,
    int? seq,
    String? entityType,
    String? entityId,
    String? action,
    String? hlc,
    String? payloadJson,
    int? createdAtMs,
  }) => SyncOp(
    opId: opId ?? this.opId,
    originDeviceId: originDeviceId ?? this.originDeviceId,
    seq: seq ?? this.seq,
    entityType: entityType ?? this.entityType,
    entityId: entityId ?? this.entityId,
    action: action ?? this.action,
    hlc: hlc ?? this.hlc,
    payloadJson: payloadJson ?? this.payloadJson,
    createdAtMs: createdAtMs ?? this.createdAtMs,
  );
  SyncOp copyWithCompanion(SyncOpsCompanion data) {
    return SyncOp(
      opId: data.opId.present ? data.opId.value : this.opId,
      originDeviceId: data.originDeviceId.present
          ? data.originDeviceId.value
          : this.originDeviceId,
      seq: data.seq.present ? data.seq.value : this.seq,
      entityType: data.entityType.present
          ? data.entityType.value
          : this.entityType,
      entityId: data.entityId.present ? data.entityId.value : this.entityId,
      action: data.action.present ? data.action.value : this.action,
      hlc: data.hlc.present ? data.hlc.value : this.hlc,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncOp(')
          ..write('opId: $opId, ')
          ..write('originDeviceId: $originDeviceId, ')
          ..write('seq: $seq, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('action: $action, ')
          ..write('hlc: $hlc, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    opId,
    originDeviceId,
    seq,
    entityType,
    entityId,
    action,
    hlc,
    payloadJson,
    createdAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncOp &&
          other.opId == this.opId &&
          other.originDeviceId == this.originDeviceId &&
          other.seq == this.seq &&
          other.entityType == this.entityType &&
          other.entityId == this.entityId &&
          other.action == this.action &&
          other.hlc == this.hlc &&
          other.payloadJson == this.payloadJson &&
          other.createdAtMs == this.createdAtMs);
}

class SyncOpsCompanion extends UpdateCompanion<SyncOp> {
  final Value<String> opId;
  final Value<String> originDeviceId;
  final Value<int> seq;
  final Value<String> entityType;
  final Value<String> entityId;
  final Value<String> action;
  final Value<String> hlc;
  final Value<String> payloadJson;
  final Value<int> createdAtMs;
  final Value<int> rowid;
  const SyncOpsCompanion({
    this.opId = const Value.absent(),
    this.originDeviceId = const Value.absent(),
    this.seq = const Value.absent(),
    this.entityType = const Value.absent(),
    this.entityId = const Value.absent(),
    this.action = const Value.absent(),
    this.hlc = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncOpsCompanion.insert({
    required String opId,
    required String originDeviceId,
    required int seq,
    required String entityType,
    required String entityId,
    required String action,
    required String hlc,
    required String payloadJson,
    required int createdAtMs,
    this.rowid = const Value.absent(),
  }) : opId = Value(opId),
       originDeviceId = Value(originDeviceId),
       seq = Value(seq),
       entityType = Value(entityType),
       entityId = Value(entityId),
       action = Value(action),
       hlc = Value(hlc),
       payloadJson = Value(payloadJson),
       createdAtMs = Value(createdAtMs);
  static Insertable<SyncOp> custom({
    Expression<String>? opId,
    Expression<String>? originDeviceId,
    Expression<int>? seq,
    Expression<String>? entityType,
    Expression<String>? entityId,
    Expression<String>? action,
    Expression<String>? hlc,
    Expression<String>? payloadJson,
    Expression<int>? createdAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (opId != null) 'op_id': opId,
      if (originDeviceId != null) 'origin_device_id': originDeviceId,
      if (seq != null) 'seq': seq,
      if (entityType != null) 'entity_type': entityType,
      if (entityId != null) 'entity_id': entityId,
      if (action != null) 'action': action,
      if (hlc != null) 'hlc': hlc,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncOpsCompanion copyWith({
    Value<String>? opId,
    Value<String>? originDeviceId,
    Value<int>? seq,
    Value<String>? entityType,
    Value<String>? entityId,
    Value<String>? action,
    Value<String>? hlc,
    Value<String>? payloadJson,
    Value<int>? createdAtMs,
    Value<int>? rowid,
  }) {
    return SyncOpsCompanion(
      opId: opId ?? this.opId,
      originDeviceId: originDeviceId ?? this.originDeviceId,
      seq: seq ?? this.seq,
      entityType: entityType ?? this.entityType,
      entityId: entityId ?? this.entityId,
      action: action ?? this.action,
      hlc: hlc ?? this.hlc,
      payloadJson: payloadJson ?? this.payloadJson,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (opId.present) {
      map['op_id'] = Variable<String>(opId.value);
    }
    if (originDeviceId.present) {
      map['origin_device_id'] = Variable<String>(originDeviceId.value);
    }
    if (seq.present) {
      map['seq'] = Variable<int>(seq.value);
    }
    if (entityType.present) {
      map['entity_type'] = Variable<String>(entityType.value);
    }
    if (entityId.present) {
      map['entity_id'] = Variable<String>(entityId.value);
    }
    if (action.present) {
      map['action'] = Variable<String>(action.value);
    }
    if (hlc.present) {
      map['hlc'] = Variable<String>(hlc.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncOpsCompanion(')
          ..write('opId: $opId, ')
          ..write('originDeviceId: $originDeviceId, ')
          ..write('seq: $seq, ')
          ..write('entityType: $entityType, ')
          ..write('entityId: $entityId, ')
          ..write('action: $action, ')
          ..write('hlc: $hlc, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PeersTable extends Peers with TableInfo<$PeersTable, Peer> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PeersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceTypeMeta = const VerificationMeta(
    'deviceType',
  );
  @override
  late final GeneratedColumn<String> deviceType = GeneratedColumn<String>(
    'device_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _certFingerprintMeta = const VerificationMeta(
    'certFingerprint',
  );
  @override
  late final GeneratedColumn<String> certFingerprint = GeneratedColumn<String>(
    'cert_fingerprint',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastKnownIpMeta = const VerificationMeta(
    'lastKnownIp',
  );
  @override
  late final GeneratedColumn<String> lastKnownIp = GeneratedColumn<String>(
    'last_known_ip',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tailscaleIpMeta = const VerificationMeta(
    'tailscaleIp',
  );
  @override
  late final GeneratedColumn<String> tailscaleIp = GeneratedColumn<String>(
    'tailscale_ip',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastKnownPortMeta = const VerificationMeta(
    'lastKnownPort',
  );
  @override
  late final GeneratedColumn<int> lastKnownPort = GeneratedColumn<int>(
    'last_known_port',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(53318),
  );
  static const VerificationMeta _lastInterfaceMeta = const VerificationMeta(
    'lastInterface',
  );
  @override
  late final GeneratedColumn<String> lastInterface = GeneratedColumn<String>(
    'last_interface',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastEpochIdMeta = const VerificationMeta(
    'lastEpochId',
  );
  @override
  late final GeneratedColumn<String> lastEpochId = GeneratedColumn<String>(
    'last_epoch_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastAckedSeqMeta = const VerificationMeta(
    'lastAckedSeq',
  );
  @override
  late final GeneratedColumn<int> lastAckedSeq = GeneratedColumn<int>(
    'last_acked_seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _highestProtoVersionMeta =
      const VerificationMeta('highestProtoVersion');
  @override
  late final GeneratedColumn<int> highestProtoVersion = GeneratedColumn<int>(
    'highest_proto_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _autoAcceptFilesMeta = const VerificationMeta(
    'autoAcceptFiles',
  );
  @override
  late final GeneratedColumn<bool> autoAcceptFiles = GeneratedColumn<bool>(
    'auto_accept_files',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("auto_accept_files" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _pairedAtMsMeta = const VerificationMeta(
    'pairedAtMs',
  );
  @override
  late final GeneratedColumn<int> pairedAtMs = GeneratedColumn<int>(
    'paired_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastSeenMsMeta = const VerificationMeta(
    'lastSeenMs',
  );
  @override
  late final GeneratedColumn<int> lastSeenMs = GeneratedColumn<int>(
    'last_seen_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    deviceId,
    name,
    deviceType,
    certFingerprint,
    lastKnownIp,
    tailscaleIp,
    lastKnownPort,
    lastInterface,
    lastEpochId,
    lastAckedSeq,
    highestProtoVersion,
    autoAcceptFiles,
    pairedAtMs,
    lastSeenMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'peers';
  @override
  VerificationContext validateIntegrity(
    Insertable<Peer> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('device_type')) {
      context.handle(
        _deviceTypeMeta,
        deviceType.isAcceptableOrUnknown(data['device_type']!, _deviceTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceTypeMeta);
    }
    if (data.containsKey('cert_fingerprint')) {
      context.handle(
        _certFingerprintMeta,
        certFingerprint.isAcceptableOrUnknown(
          data['cert_fingerprint']!,
          _certFingerprintMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_certFingerprintMeta);
    }
    if (data.containsKey('last_known_ip')) {
      context.handle(
        _lastKnownIpMeta,
        lastKnownIp.isAcceptableOrUnknown(
          data['last_known_ip']!,
          _lastKnownIpMeta,
        ),
      );
    }
    if (data.containsKey('tailscale_ip')) {
      context.handle(
        _tailscaleIpMeta,
        tailscaleIp.isAcceptableOrUnknown(
          data['tailscale_ip']!,
          _tailscaleIpMeta,
        ),
      );
    }
    if (data.containsKey('last_known_port')) {
      context.handle(
        _lastKnownPortMeta,
        lastKnownPort.isAcceptableOrUnknown(
          data['last_known_port']!,
          _lastKnownPortMeta,
        ),
      );
    }
    if (data.containsKey('last_interface')) {
      context.handle(
        _lastInterfaceMeta,
        lastInterface.isAcceptableOrUnknown(
          data['last_interface']!,
          _lastInterfaceMeta,
        ),
      );
    }
    if (data.containsKey('last_epoch_id')) {
      context.handle(
        _lastEpochIdMeta,
        lastEpochId.isAcceptableOrUnknown(
          data['last_epoch_id']!,
          _lastEpochIdMeta,
        ),
      );
    }
    if (data.containsKey('last_acked_seq')) {
      context.handle(
        _lastAckedSeqMeta,
        lastAckedSeq.isAcceptableOrUnknown(
          data['last_acked_seq']!,
          _lastAckedSeqMeta,
        ),
      );
    }
    if (data.containsKey('highest_proto_version')) {
      context.handle(
        _highestProtoVersionMeta,
        highestProtoVersion.isAcceptableOrUnknown(
          data['highest_proto_version']!,
          _highestProtoVersionMeta,
        ),
      );
    }
    if (data.containsKey('auto_accept_files')) {
      context.handle(
        _autoAcceptFilesMeta,
        autoAcceptFiles.isAcceptableOrUnknown(
          data['auto_accept_files']!,
          _autoAcceptFilesMeta,
        ),
      );
    }
    if (data.containsKey('paired_at_ms')) {
      context.handle(
        _pairedAtMsMeta,
        pairedAtMs.isAcceptableOrUnknown(
          data['paired_at_ms']!,
          _pairedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_pairedAtMsMeta);
    }
    if (data.containsKey('last_seen_ms')) {
      context.handle(
        _lastSeenMsMeta,
        lastSeenMs.isAcceptableOrUnknown(
          data['last_seen_ms']!,
          _lastSeenMsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {deviceId};
  @override
  Peer map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Peer(
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      deviceType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_type'],
      )!,
      certFingerprint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cert_fingerprint'],
      )!,
      lastKnownIp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_known_ip'],
      ),
      tailscaleIp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tailscale_ip'],
      ),
      lastKnownPort: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_known_port'],
      )!,
      lastInterface: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_interface'],
      ),
      lastEpochId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_epoch_id'],
      ),
      lastAckedSeq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_acked_seq'],
      )!,
      highestProtoVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}highest_proto_version'],
      )!,
      autoAcceptFiles: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}auto_accept_files'],
      )!,
      pairedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}paired_at_ms'],
      )!,
      lastSeenMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_seen_ms'],
      ),
    );
  }

  @override
  $PeersTable createAlias(String alias) {
    return $PeersTable(attachedDatabase, alias);
  }
}

class Peer extends DataClass implements Insertable<Peer> {
  final String deviceId;
  final String name;
  final String deviceType;
  final String certFingerprint;
  final String? lastKnownIp;
  final String? tailscaleIp;
  final int lastKnownPort;
  final String? lastInterface;
  final String? lastEpochId;
  final int lastAckedSeq;
  final int highestProtoVersion;
  final bool autoAcceptFiles;
  final int pairedAtMs;
  final int? lastSeenMs;
  const Peer({
    required this.deviceId,
    required this.name,
    required this.deviceType,
    required this.certFingerprint,
    this.lastKnownIp,
    this.tailscaleIp,
    required this.lastKnownPort,
    this.lastInterface,
    this.lastEpochId,
    required this.lastAckedSeq,
    required this.highestProtoVersion,
    required this.autoAcceptFiles,
    required this.pairedAtMs,
    this.lastSeenMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['device_id'] = Variable<String>(deviceId);
    map['name'] = Variable<String>(name);
    map['device_type'] = Variable<String>(deviceType);
    map['cert_fingerprint'] = Variable<String>(certFingerprint);
    if (!nullToAbsent || lastKnownIp != null) {
      map['last_known_ip'] = Variable<String>(lastKnownIp);
    }
    if (!nullToAbsent || tailscaleIp != null) {
      map['tailscale_ip'] = Variable<String>(tailscaleIp);
    }
    map['last_known_port'] = Variable<int>(lastKnownPort);
    if (!nullToAbsent || lastInterface != null) {
      map['last_interface'] = Variable<String>(lastInterface);
    }
    if (!nullToAbsent || lastEpochId != null) {
      map['last_epoch_id'] = Variable<String>(lastEpochId);
    }
    map['last_acked_seq'] = Variable<int>(lastAckedSeq);
    map['highest_proto_version'] = Variable<int>(highestProtoVersion);
    map['auto_accept_files'] = Variable<bool>(autoAcceptFiles);
    map['paired_at_ms'] = Variable<int>(pairedAtMs);
    if (!nullToAbsent || lastSeenMs != null) {
      map['last_seen_ms'] = Variable<int>(lastSeenMs);
    }
    return map;
  }

  PeersCompanion toCompanion(bool nullToAbsent) {
    return PeersCompanion(
      deviceId: Value(deviceId),
      name: Value(name),
      deviceType: Value(deviceType),
      certFingerprint: Value(certFingerprint),
      lastKnownIp: lastKnownIp == null && nullToAbsent
          ? const Value.absent()
          : Value(lastKnownIp),
      tailscaleIp: tailscaleIp == null && nullToAbsent
          ? const Value.absent()
          : Value(tailscaleIp),
      lastKnownPort: Value(lastKnownPort),
      lastInterface: lastInterface == null && nullToAbsent
          ? const Value.absent()
          : Value(lastInterface),
      lastEpochId: lastEpochId == null && nullToAbsent
          ? const Value.absent()
          : Value(lastEpochId),
      lastAckedSeq: Value(lastAckedSeq),
      highestProtoVersion: Value(highestProtoVersion),
      autoAcceptFiles: Value(autoAcceptFiles),
      pairedAtMs: Value(pairedAtMs),
      lastSeenMs: lastSeenMs == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSeenMs),
    );
  }

  factory Peer.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Peer(
      deviceId: serializer.fromJson<String>(json['deviceId']),
      name: serializer.fromJson<String>(json['name']),
      deviceType: serializer.fromJson<String>(json['deviceType']),
      certFingerprint: serializer.fromJson<String>(json['certFingerprint']),
      lastKnownIp: serializer.fromJson<String?>(json['lastKnownIp']),
      tailscaleIp: serializer.fromJson<String?>(json['tailscaleIp']),
      lastKnownPort: serializer.fromJson<int>(json['lastKnownPort']),
      lastInterface: serializer.fromJson<String?>(json['lastInterface']),
      lastEpochId: serializer.fromJson<String?>(json['lastEpochId']),
      lastAckedSeq: serializer.fromJson<int>(json['lastAckedSeq']),
      highestProtoVersion: serializer.fromJson<int>(
        json['highestProtoVersion'],
      ),
      autoAcceptFiles: serializer.fromJson<bool>(json['autoAcceptFiles']),
      pairedAtMs: serializer.fromJson<int>(json['pairedAtMs']),
      lastSeenMs: serializer.fromJson<int?>(json['lastSeenMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'deviceId': serializer.toJson<String>(deviceId),
      'name': serializer.toJson<String>(name),
      'deviceType': serializer.toJson<String>(deviceType),
      'certFingerprint': serializer.toJson<String>(certFingerprint),
      'lastKnownIp': serializer.toJson<String?>(lastKnownIp),
      'tailscaleIp': serializer.toJson<String?>(tailscaleIp),
      'lastKnownPort': serializer.toJson<int>(lastKnownPort),
      'lastInterface': serializer.toJson<String?>(lastInterface),
      'lastEpochId': serializer.toJson<String?>(lastEpochId),
      'lastAckedSeq': serializer.toJson<int>(lastAckedSeq),
      'highestProtoVersion': serializer.toJson<int>(highestProtoVersion),
      'autoAcceptFiles': serializer.toJson<bool>(autoAcceptFiles),
      'pairedAtMs': serializer.toJson<int>(pairedAtMs),
      'lastSeenMs': serializer.toJson<int?>(lastSeenMs),
    };
  }

  Peer copyWith({
    String? deviceId,
    String? name,
    String? deviceType,
    String? certFingerprint,
    Value<String?> lastKnownIp = const Value.absent(),
    Value<String?> tailscaleIp = const Value.absent(),
    int? lastKnownPort,
    Value<String?> lastInterface = const Value.absent(),
    Value<String?> lastEpochId = const Value.absent(),
    int? lastAckedSeq,
    int? highestProtoVersion,
    bool? autoAcceptFiles,
    int? pairedAtMs,
    Value<int?> lastSeenMs = const Value.absent(),
  }) => Peer(
    deviceId: deviceId ?? this.deviceId,
    name: name ?? this.name,
    deviceType: deviceType ?? this.deviceType,
    certFingerprint: certFingerprint ?? this.certFingerprint,
    lastKnownIp: lastKnownIp.present ? lastKnownIp.value : this.lastKnownIp,
    tailscaleIp: tailscaleIp.present ? tailscaleIp.value : this.tailscaleIp,
    lastKnownPort: lastKnownPort ?? this.lastKnownPort,
    lastInterface: lastInterface.present
        ? lastInterface.value
        : this.lastInterface,
    lastEpochId: lastEpochId.present ? lastEpochId.value : this.lastEpochId,
    lastAckedSeq: lastAckedSeq ?? this.lastAckedSeq,
    highestProtoVersion: highestProtoVersion ?? this.highestProtoVersion,
    autoAcceptFiles: autoAcceptFiles ?? this.autoAcceptFiles,
    pairedAtMs: pairedAtMs ?? this.pairedAtMs,
    lastSeenMs: lastSeenMs.present ? lastSeenMs.value : this.lastSeenMs,
  );
  Peer copyWithCompanion(PeersCompanion data) {
    return Peer(
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      name: data.name.present ? data.name.value : this.name,
      deviceType: data.deviceType.present
          ? data.deviceType.value
          : this.deviceType,
      certFingerprint: data.certFingerprint.present
          ? data.certFingerprint.value
          : this.certFingerprint,
      lastKnownIp: data.lastKnownIp.present
          ? data.lastKnownIp.value
          : this.lastKnownIp,
      tailscaleIp: data.tailscaleIp.present
          ? data.tailscaleIp.value
          : this.tailscaleIp,
      lastKnownPort: data.lastKnownPort.present
          ? data.lastKnownPort.value
          : this.lastKnownPort,
      lastInterface: data.lastInterface.present
          ? data.lastInterface.value
          : this.lastInterface,
      lastEpochId: data.lastEpochId.present
          ? data.lastEpochId.value
          : this.lastEpochId,
      lastAckedSeq: data.lastAckedSeq.present
          ? data.lastAckedSeq.value
          : this.lastAckedSeq,
      highestProtoVersion: data.highestProtoVersion.present
          ? data.highestProtoVersion.value
          : this.highestProtoVersion,
      autoAcceptFiles: data.autoAcceptFiles.present
          ? data.autoAcceptFiles.value
          : this.autoAcceptFiles,
      pairedAtMs: data.pairedAtMs.present
          ? data.pairedAtMs.value
          : this.pairedAtMs,
      lastSeenMs: data.lastSeenMs.present
          ? data.lastSeenMs.value
          : this.lastSeenMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Peer(')
          ..write('deviceId: $deviceId, ')
          ..write('name: $name, ')
          ..write('deviceType: $deviceType, ')
          ..write('certFingerprint: $certFingerprint, ')
          ..write('lastKnownIp: $lastKnownIp, ')
          ..write('tailscaleIp: $tailscaleIp, ')
          ..write('lastKnownPort: $lastKnownPort, ')
          ..write('lastInterface: $lastInterface, ')
          ..write('lastEpochId: $lastEpochId, ')
          ..write('lastAckedSeq: $lastAckedSeq, ')
          ..write('highestProtoVersion: $highestProtoVersion, ')
          ..write('autoAcceptFiles: $autoAcceptFiles, ')
          ..write('pairedAtMs: $pairedAtMs, ')
          ..write('lastSeenMs: $lastSeenMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    deviceId,
    name,
    deviceType,
    certFingerprint,
    lastKnownIp,
    tailscaleIp,
    lastKnownPort,
    lastInterface,
    lastEpochId,
    lastAckedSeq,
    highestProtoVersion,
    autoAcceptFiles,
    pairedAtMs,
    lastSeenMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Peer &&
          other.deviceId == this.deviceId &&
          other.name == this.name &&
          other.deviceType == this.deviceType &&
          other.certFingerprint == this.certFingerprint &&
          other.lastKnownIp == this.lastKnownIp &&
          other.tailscaleIp == this.tailscaleIp &&
          other.lastKnownPort == this.lastKnownPort &&
          other.lastInterface == this.lastInterface &&
          other.lastEpochId == this.lastEpochId &&
          other.lastAckedSeq == this.lastAckedSeq &&
          other.highestProtoVersion == this.highestProtoVersion &&
          other.autoAcceptFiles == this.autoAcceptFiles &&
          other.pairedAtMs == this.pairedAtMs &&
          other.lastSeenMs == this.lastSeenMs);
}

class PeersCompanion extends UpdateCompanion<Peer> {
  final Value<String> deviceId;
  final Value<String> name;
  final Value<String> deviceType;
  final Value<String> certFingerprint;
  final Value<String?> lastKnownIp;
  final Value<String?> tailscaleIp;
  final Value<int> lastKnownPort;
  final Value<String?> lastInterface;
  final Value<String?> lastEpochId;
  final Value<int> lastAckedSeq;
  final Value<int> highestProtoVersion;
  final Value<bool> autoAcceptFiles;
  final Value<int> pairedAtMs;
  final Value<int?> lastSeenMs;
  final Value<int> rowid;
  const PeersCompanion({
    this.deviceId = const Value.absent(),
    this.name = const Value.absent(),
    this.deviceType = const Value.absent(),
    this.certFingerprint = const Value.absent(),
    this.lastKnownIp = const Value.absent(),
    this.tailscaleIp = const Value.absent(),
    this.lastKnownPort = const Value.absent(),
    this.lastInterface = const Value.absent(),
    this.lastEpochId = const Value.absent(),
    this.lastAckedSeq = const Value.absent(),
    this.highestProtoVersion = const Value.absent(),
    this.autoAcceptFiles = const Value.absent(),
    this.pairedAtMs = const Value.absent(),
    this.lastSeenMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PeersCompanion.insert({
    required String deviceId,
    required String name,
    required String deviceType,
    required String certFingerprint,
    this.lastKnownIp = const Value.absent(),
    this.tailscaleIp = const Value.absent(),
    this.lastKnownPort = const Value.absent(),
    this.lastInterface = const Value.absent(),
    this.lastEpochId = const Value.absent(),
    this.lastAckedSeq = const Value.absent(),
    this.highestProtoVersion = const Value.absent(),
    this.autoAcceptFiles = const Value.absent(),
    required int pairedAtMs,
    this.lastSeenMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : deviceId = Value(deviceId),
       name = Value(name),
       deviceType = Value(deviceType),
       certFingerprint = Value(certFingerprint),
       pairedAtMs = Value(pairedAtMs);
  static Insertable<Peer> custom({
    Expression<String>? deviceId,
    Expression<String>? name,
    Expression<String>? deviceType,
    Expression<String>? certFingerprint,
    Expression<String>? lastKnownIp,
    Expression<String>? tailscaleIp,
    Expression<int>? lastKnownPort,
    Expression<String>? lastInterface,
    Expression<String>? lastEpochId,
    Expression<int>? lastAckedSeq,
    Expression<int>? highestProtoVersion,
    Expression<bool>? autoAcceptFiles,
    Expression<int>? pairedAtMs,
    Expression<int>? lastSeenMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (deviceId != null) 'device_id': deviceId,
      if (name != null) 'name': name,
      if (deviceType != null) 'device_type': deviceType,
      if (certFingerprint != null) 'cert_fingerprint': certFingerprint,
      if (lastKnownIp != null) 'last_known_ip': lastKnownIp,
      if (tailscaleIp != null) 'tailscale_ip': tailscaleIp,
      if (lastKnownPort != null) 'last_known_port': lastKnownPort,
      if (lastInterface != null) 'last_interface': lastInterface,
      if (lastEpochId != null) 'last_epoch_id': lastEpochId,
      if (lastAckedSeq != null) 'last_acked_seq': lastAckedSeq,
      if (highestProtoVersion != null)
        'highest_proto_version': highestProtoVersion,
      if (autoAcceptFiles != null) 'auto_accept_files': autoAcceptFiles,
      if (pairedAtMs != null) 'paired_at_ms': pairedAtMs,
      if (lastSeenMs != null) 'last_seen_ms': lastSeenMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PeersCompanion copyWith({
    Value<String>? deviceId,
    Value<String>? name,
    Value<String>? deviceType,
    Value<String>? certFingerprint,
    Value<String?>? lastKnownIp,
    Value<String?>? tailscaleIp,
    Value<int>? lastKnownPort,
    Value<String?>? lastInterface,
    Value<String?>? lastEpochId,
    Value<int>? lastAckedSeq,
    Value<int>? highestProtoVersion,
    Value<bool>? autoAcceptFiles,
    Value<int>? pairedAtMs,
    Value<int?>? lastSeenMs,
    Value<int>? rowid,
  }) {
    return PeersCompanion(
      deviceId: deviceId ?? this.deviceId,
      name: name ?? this.name,
      deviceType: deviceType ?? this.deviceType,
      certFingerprint: certFingerprint ?? this.certFingerprint,
      lastKnownIp: lastKnownIp ?? this.lastKnownIp,
      tailscaleIp: tailscaleIp ?? this.tailscaleIp,
      lastKnownPort: lastKnownPort ?? this.lastKnownPort,
      lastInterface: lastInterface ?? this.lastInterface,
      lastEpochId: lastEpochId ?? this.lastEpochId,
      lastAckedSeq: lastAckedSeq ?? this.lastAckedSeq,
      highestProtoVersion: highestProtoVersion ?? this.highestProtoVersion,
      autoAcceptFiles: autoAcceptFiles ?? this.autoAcceptFiles,
      pairedAtMs: pairedAtMs ?? this.pairedAtMs,
      lastSeenMs: lastSeenMs ?? this.lastSeenMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (deviceType.present) {
      map['device_type'] = Variable<String>(deviceType.value);
    }
    if (certFingerprint.present) {
      map['cert_fingerprint'] = Variable<String>(certFingerprint.value);
    }
    if (lastKnownIp.present) {
      map['last_known_ip'] = Variable<String>(lastKnownIp.value);
    }
    if (tailscaleIp.present) {
      map['tailscale_ip'] = Variable<String>(tailscaleIp.value);
    }
    if (lastKnownPort.present) {
      map['last_known_port'] = Variable<int>(lastKnownPort.value);
    }
    if (lastInterface.present) {
      map['last_interface'] = Variable<String>(lastInterface.value);
    }
    if (lastEpochId.present) {
      map['last_epoch_id'] = Variable<String>(lastEpochId.value);
    }
    if (lastAckedSeq.present) {
      map['last_acked_seq'] = Variable<int>(lastAckedSeq.value);
    }
    if (highestProtoVersion.present) {
      map['highest_proto_version'] = Variable<int>(highestProtoVersion.value);
    }
    if (autoAcceptFiles.present) {
      map['auto_accept_files'] = Variable<bool>(autoAcceptFiles.value);
    }
    if (pairedAtMs.present) {
      map['paired_at_ms'] = Variable<int>(pairedAtMs.value);
    }
    if (lastSeenMs.present) {
      map['last_seen_ms'] = Variable<int>(lastSeenMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PeersCompanion(')
          ..write('deviceId: $deviceId, ')
          ..write('name: $name, ')
          ..write('deviceType: $deviceType, ')
          ..write('certFingerprint: $certFingerprint, ')
          ..write('lastKnownIp: $lastKnownIp, ')
          ..write('tailscaleIp: $tailscaleIp, ')
          ..write('lastKnownPort: $lastKnownPort, ')
          ..write('lastInterface: $lastInterface, ')
          ..write('lastEpochId: $lastEpochId, ')
          ..write('lastAckedSeq: $lastAckedSeq, ')
          ..write('highestProtoVersion: $highestProtoVersion, ')
          ..write('autoAcceptFiles: $autoAcceptFiles, ')
          ..write('pairedAtMs: $pairedAtMs, ')
          ..write('lastSeenMs: $lastSeenMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FileTransfersTable extends FileTransfers
    with TableInfo<$FileTransfersTable, FileTransfer> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FileTransfersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _transferIdMeta = const VerificationMeta(
    'transferId',
  );
  @override
  late final GeneratedColumn<String> transferId = GeneratedColumn<String>(
    'transfer_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _peerDeviceIdMeta = const VerificationMeta(
    'peerDeviceId',
  );
  @override
  late final GeneratedColumn<String> peerDeviceId = GeneratedColumn<String>(
    'peer_device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _peerNameMeta = const VerificationMeta(
    'peerName',
  );
  @override
  late final GeneratedColumn<String> peerName = GeneratedColumn<String>(
    'peer_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _directionMeta = const VerificationMeta(
    'direction',
  );
  @override
  late final GeneratedColumn<String> direction = GeneratedColumn<String>(
    'direction',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta(
    'localPath',
  );
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _totalBytesMeta = const VerificationMeta(
    'totalBytes',
  );
  @override
  late final GeneratedColumn<int> totalBytes = GeneratedColumn<int>(
    'total_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _transferredBytesMeta = const VerificationMeta(
    'transferredBytes',
  );
  @override
  late final GeneratedColumn<int> transferredBytes = GeneratedColumn<int>(
    'transferred_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sha256HexMeta = const VerificationMeta(
    'sha256Hex',
  );
  @override
  late final GeneratedColumn<String> sha256Hex = GeneratedColumn<String>(
    'sha256_hex',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _errorMessageMeta = const VerificationMeta(
    'errorMessage',
  );
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
    'error_message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _completedAtMsMeta = const VerificationMeta(
    'completedAtMs',
  );
  @override
  late final GeneratedColumn<int> completedAtMs = GeneratedColumn<int>(
    'completed_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    transferId,
    peerDeviceId,
    peerName,
    direction,
    fileName,
    localPath,
    totalBytes,
    transferredBytes,
    sha256Hex,
    status,
    errorMessage,
    createdAtMs,
    completedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'file_transfers';
  @override
  VerificationContext validateIntegrity(
    Insertable<FileTransfer> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('transfer_id')) {
      context.handle(
        _transferIdMeta,
        transferId.isAcceptableOrUnknown(data['transfer_id']!, _transferIdMeta),
      );
    } else if (isInserting) {
      context.missing(_transferIdMeta);
    }
    if (data.containsKey('peer_device_id')) {
      context.handle(
        _peerDeviceIdMeta,
        peerDeviceId.isAcceptableOrUnknown(
          data['peer_device_id']!,
          _peerDeviceIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_peerDeviceIdMeta);
    }
    if (data.containsKey('peer_name')) {
      context.handle(
        _peerNameMeta,
        peerName.isAcceptableOrUnknown(data['peer_name']!, _peerNameMeta),
      );
    } else if (isInserting) {
      context.missing(_peerNameMeta);
    }
    if (data.containsKey('direction')) {
      context.handle(
        _directionMeta,
        direction.isAcceptableOrUnknown(data['direction']!, _directionMeta),
      );
    } else if (isInserting) {
      context.missing(_directionMeta);
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    } else if (isInserting) {
      context.missing(_localPathMeta);
    }
    if (data.containsKey('total_bytes')) {
      context.handle(
        _totalBytesMeta,
        totalBytes.isAcceptableOrUnknown(data['total_bytes']!, _totalBytesMeta),
      );
    } else if (isInserting) {
      context.missing(_totalBytesMeta);
    }
    if (data.containsKey('transferred_bytes')) {
      context.handle(
        _transferredBytesMeta,
        transferredBytes.isAcceptableOrUnknown(
          data['transferred_bytes']!,
          _transferredBytesMeta,
        ),
      );
    }
    if (data.containsKey('sha256_hex')) {
      context.handle(
        _sha256HexMeta,
        sha256Hex.isAcceptableOrUnknown(data['sha256_hex']!, _sha256HexMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('error_message')) {
      context.handle(
        _errorMessageMeta,
        errorMessage.isAcceptableOrUnknown(
          data['error_message']!,
          _errorMessageMeta,
        ),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('completed_at_ms')) {
      context.handle(
        _completedAtMsMeta,
        completedAtMs.isAcceptableOrUnknown(
          data['completed_at_ms']!,
          _completedAtMsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {transferId};
  @override
  FileTransfer map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FileTransfer(
      transferId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transfer_id'],
      )!,
      peerDeviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}peer_device_id'],
      )!,
      peerName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}peer_name'],
      )!,
      direction: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}direction'],
      )!,
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      )!,
      totalBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_bytes'],
      )!,
      transferredBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}transferred_bytes'],
      )!,
      sha256Hex: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sha256_hex'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      errorMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_message'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      completedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}completed_at_ms'],
      ),
    );
  }

  @override
  $FileTransfersTable createAlias(String alias) {
    return $FileTransfersTable(attachedDatabase, alias);
  }
}

class FileTransfer extends DataClass implements Insertable<FileTransfer> {
  final String transferId;
  final String peerDeviceId;
  final String peerName;
  final String direction;
  final String fileName;
  final String localPath;
  final int totalBytes;
  final int transferredBytes;
  final String? sha256Hex;

  /// 'offered' | 'active' | 'verifying' | 'completed' | 'failed' | 'rejected' | 'cancelled'
  final String status;
  final String? errorMessage;
  final int createdAtMs;
  final int? completedAtMs;
  const FileTransfer({
    required this.transferId,
    required this.peerDeviceId,
    required this.peerName,
    required this.direction,
    required this.fileName,
    required this.localPath,
    required this.totalBytes,
    required this.transferredBytes,
    this.sha256Hex,
    required this.status,
    this.errorMessage,
    required this.createdAtMs,
    this.completedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['transfer_id'] = Variable<String>(transferId);
    map['peer_device_id'] = Variable<String>(peerDeviceId);
    map['peer_name'] = Variable<String>(peerName);
    map['direction'] = Variable<String>(direction);
    map['file_name'] = Variable<String>(fileName);
    map['local_path'] = Variable<String>(localPath);
    map['total_bytes'] = Variable<int>(totalBytes);
    map['transferred_bytes'] = Variable<int>(transferredBytes);
    if (!nullToAbsent || sha256Hex != null) {
      map['sha256_hex'] = Variable<String>(sha256Hex);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || errorMessage != null) {
      map['error_message'] = Variable<String>(errorMessage);
    }
    map['created_at_ms'] = Variable<int>(createdAtMs);
    if (!nullToAbsent || completedAtMs != null) {
      map['completed_at_ms'] = Variable<int>(completedAtMs);
    }
    return map;
  }

  FileTransfersCompanion toCompanion(bool nullToAbsent) {
    return FileTransfersCompanion(
      transferId: Value(transferId),
      peerDeviceId: Value(peerDeviceId),
      peerName: Value(peerName),
      direction: Value(direction),
      fileName: Value(fileName),
      localPath: Value(localPath),
      totalBytes: Value(totalBytes),
      transferredBytes: Value(transferredBytes),
      sha256Hex: sha256Hex == null && nullToAbsent
          ? const Value.absent()
          : Value(sha256Hex),
      status: Value(status),
      errorMessage: errorMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorMessage),
      createdAtMs: Value(createdAtMs),
      completedAtMs: completedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAtMs),
    );
  }

  factory FileTransfer.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FileTransfer(
      transferId: serializer.fromJson<String>(json['transferId']),
      peerDeviceId: serializer.fromJson<String>(json['peerDeviceId']),
      peerName: serializer.fromJson<String>(json['peerName']),
      direction: serializer.fromJson<String>(json['direction']),
      fileName: serializer.fromJson<String>(json['fileName']),
      localPath: serializer.fromJson<String>(json['localPath']),
      totalBytes: serializer.fromJson<int>(json['totalBytes']),
      transferredBytes: serializer.fromJson<int>(json['transferredBytes']),
      sha256Hex: serializer.fromJson<String?>(json['sha256Hex']),
      status: serializer.fromJson<String>(json['status']),
      errorMessage: serializer.fromJson<String?>(json['errorMessage']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      completedAtMs: serializer.fromJson<int?>(json['completedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'transferId': serializer.toJson<String>(transferId),
      'peerDeviceId': serializer.toJson<String>(peerDeviceId),
      'peerName': serializer.toJson<String>(peerName),
      'direction': serializer.toJson<String>(direction),
      'fileName': serializer.toJson<String>(fileName),
      'localPath': serializer.toJson<String>(localPath),
      'totalBytes': serializer.toJson<int>(totalBytes),
      'transferredBytes': serializer.toJson<int>(transferredBytes),
      'sha256Hex': serializer.toJson<String?>(sha256Hex),
      'status': serializer.toJson<String>(status),
      'errorMessage': serializer.toJson<String?>(errorMessage),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'completedAtMs': serializer.toJson<int?>(completedAtMs),
    };
  }

  FileTransfer copyWith({
    String? transferId,
    String? peerDeviceId,
    String? peerName,
    String? direction,
    String? fileName,
    String? localPath,
    int? totalBytes,
    int? transferredBytes,
    Value<String?> sha256Hex = const Value.absent(),
    String? status,
    Value<String?> errorMessage = const Value.absent(),
    int? createdAtMs,
    Value<int?> completedAtMs = const Value.absent(),
  }) => FileTransfer(
    transferId: transferId ?? this.transferId,
    peerDeviceId: peerDeviceId ?? this.peerDeviceId,
    peerName: peerName ?? this.peerName,
    direction: direction ?? this.direction,
    fileName: fileName ?? this.fileName,
    localPath: localPath ?? this.localPath,
    totalBytes: totalBytes ?? this.totalBytes,
    transferredBytes: transferredBytes ?? this.transferredBytes,
    sha256Hex: sha256Hex.present ? sha256Hex.value : this.sha256Hex,
    status: status ?? this.status,
    errorMessage: errorMessage.present ? errorMessage.value : this.errorMessage,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    completedAtMs: completedAtMs.present
        ? completedAtMs.value
        : this.completedAtMs,
  );
  FileTransfer copyWithCompanion(FileTransfersCompanion data) {
    return FileTransfer(
      transferId: data.transferId.present
          ? data.transferId.value
          : this.transferId,
      peerDeviceId: data.peerDeviceId.present
          ? data.peerDeviceId.value
          : this.peerDeviceId,
      peerName: data.peerName.present ? data.peerName.value : this.peerName,
      direction: data.direction.present ? data.direction.value : this.direction,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      totalBytes: data.totalBytes.present
          ? data.totalBytes.value
          : this.totalBytes,
      transferredBytes: data.transferredBytes.present
          ? data.transferredBytes.value
          : this.transferredBytes,
      sha256Hex: data.sha256Hex.present ? data.sha256Hex.value : this.sha256Hex,
      status: data.status.present ? data.status.value : this.status,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      completedAtMs: data.completedAtMs.present
          ? data.completedAtMs.value
          : this.completedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FileTransfer(')
          ..write('transferId: $transferId, ')
          ..write('peerDeviceId: $peerDeviceId, ')
          ..write('peerName: $peerName, ')
          ..write('direction: $direction, ')
          ..write('fileName: $fileName, ')
          ..write('localPath: $localPath, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('transferredBytes: $transferredBytes, ')
          ..write('sha256Hex: $sha256Hex, ')
          ..write('status: $status, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('completedAtMs: $completedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    transferId,
    peerDeviceId,
    peerName,
    direction,
    fileName,
    localPath,
    totalBytes,
    transferredBytes,
    sha256Hex,
    status,
    errorMessage,
    createdAtMs,
    completedAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FileTransfer &&
          other.transferId == this.transferId &&
          other.peerDeviceId == this.peerDeviceId &&
          other.peerName == this.peerName &&
          other.direction == this.direction &&
          other.fileName == this.fileName &&
          other.localPath == this.localPath &&
          other.totalBytes == this.totalBytes &&
          other.transferredBytes == this.transferredBytes &&
          other.sha256Hex == this.sha256Hex &&
          other.status == this.status &&
          other.errorMessage == this.errorMessage &&
          other.createdAtMs == this.createdAtMs &&
          other.completedAtMs == this.completedAtMs);
}

class FileTransfersCompanion extends UpdateCompanion<FileTransfer> {
  final Value<String> transferId;
  final Value<String> peerDeviceId;
  final Value<String> peerName;
  final Value<String> direction;
  final Value<String> fileName;
  final Value<String> localPath;
  final Value<int> totalBytes;
  final Value<int> transferredBytes;
  final Value<String?> sha256Hex;
  final Value<String> status;
  final Value<String?> errorMessage;
  final Value<int> createdAtMs;
  final Value<int?> completedAtMs;
  final Value<int> rowid;
  const FileTransfersCompanion({
    this.transferId = const Value.absent(),
    this.peerDeviceId = const Value.absent(),
    this.peerName = const Value.absent(),
    this.direction = const Value.absent(),
    this.fileName = const Value.absent(),
    this.localPath = const Value.absent(),
    this.totalBytes = const Value.absent(),
    this.transferredBytes = const Value.absent(),
    this.sha256Hex = const Value.absent(),
    this.status = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.completedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FileTransfersCompanion.insert({
    required String transferId,
    required String peerDeviceId,
    required String peerName,
    required String direction,
    required String fileName,
    required String localPath,
    required int totalBytes,
    this.transferredBytes = const Value.absent(),
    this.sha256Hex = const Value.absent(),
    required String status,
    this.errorMessage = const Value.absent(),
    required int createdAtMs,
    this.completedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : transferId = Value(transferId),
       peerDeviceId = Value(peerDeviceId),
       peerName = Value(peerName),
       direction = Value(direction),
       fileName = Value(fileName),
       localPath = Value(localPath),
       totalBytes = Value(totalBytes),
       status = Value(status),
       createdAtMs = Value(createdAtMs);
  static Insertable<FileTransfer> custom({
    Expression<String>? transferId,
    Expression<String>? peerDeviceId,
    Expression<String>? peerName,
    Expression<String>? direction,
    Expression<String>? fileName,
    Expression<String>? localPath,
    Expression<int>? totalBytes,
    Expression<int>? transferredBytes,
    Expression<String>? sha256Hex,
    Expression<String>? status,
    Expression<String>? errorMessage,
    Expression<int>? createdAtMs,
    Expression<int>? completedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (transferId != null) 'transfer_id': transferId,
      if (peerDeviceId != null) 'peer_device_id': peerDeviceId,
      if (peerName != null) 'peer_name': peerName,
      if (direction != null) 'direction': direction,
      if (fileName != null) 'file_name': fileName,
      if (localPath != null) 'local_path': localPath,
      if (totalBytes != null) 'total_bytes': totalBytes,
      if (transferredBytes != null) 'transferred_bytes': transferredBytes,
      if (sha256Hex != null) 'sha256_hex': sha256Hex,
      if (status != null) 'status': status,
      if (errorMessage != null) 'error_message': errorMessage,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (completedAtMs != null) 'completed_at_ms': completedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FileTransfersCompanion copyWith({
    Value<String>? transferId,
    Value<String>? peerDeviceId,
    Value<String>? peerName,
    Value<String>? direction,
    Value<String>? fileName,
    Value<String>? localPath,
    Value<int>? totalBytes,
    Value<int>? transferredBytes,
    Value<String?>? sha256Hex,
    Value<String>? status,
    Value<String?>? errorMessage,
    Value<int>? createdAtMs,
    Value<int?>? completedAtMs,
    Value<int>? rowid,
  }) {
    return FileTransfersCompanion(
      transferId: transferId ?? this.transferId,
      peerDeviceId: peerDeviceId ?? this.peerDeviceId,
      peerName: peerName ?? this.peerName,
      direction: direction ?? this.direction,
      fileName: fileName ?? this.fileName,
      localPath: localPath ?? this.localPath,
      totalBytes: totalBytes ?? this.totalBytes,
      transferredBytes: transferredBytes ?? this.transferredBytes,
      sha256Hex: sha256Hex ?? this.sha256Hex,
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      completedAtMs: completedAtMs ?? this.completedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (transferId.present) {
      map['transfer_id'] = Variable<String>(transferId.value);
    }
    if (peerDeviceId.present) {
      map['peer_device_id'] = Variable<String>(peerDeviceId.value);
    }
    if (peerName.present) {
      map['peer_name'] = Variable<String>(peerName.value);
    }
    if (direction.present) {
      map['direction'] = Variable<String>(direction.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (totalBytes.present) {
      map['total_bytes'] = Variable<int>(totalBytes.value);
    }
    if (transferredBytes.present) {
      map['transferred_bytes'] = Variable<int>(transferredBytes.value);
    }
    if (sha256Hex.present) {
      map['sha256_hex'] = Variable<String>(sha256Hex.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (completedAtMs.present) {
      map['completed_at_ms'] = Variable<int>(completedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FileTransfersCompanion(')
          ..write('transferId: $transferId, ')
          ..write('peerDeviceId: $peerDeviceId, ')
          ..write('peerName: $peerName, ')
          ..write('direction: $direction, ')
          ..write('fileName: $fileName, ')
          ..write('localPath: $localPath, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('transferredBytes: $transferredBytes, ')
          ..write('sha256Hex: $sha256Hex, ')
          ..write('status: $status, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('completedAtMs: $completedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RejectedAttemptsTable extends RejectedAttempts
    with TableInfo<$RejectedAttemptsTable, RejectedAttempt> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RejectedAttemptsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _claimedNameMeta = const VerificationMeta(
    'claimedName',
  );
  @override
  late final GeneratedColumn<String> claimedName = GeneratedColumn<String>(
    'claimed_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _remoteIpMeta = const VerificationMeta(
    'remoteIp',
  );
  @override
  late final GeneratedColumn<String> remoteIp = GeneratedColumn<String>(
    'remote_ip',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fingerprintMeta = const VerificationMeta(
    'fingerprint',
  );
  @override
  late final GeneratedColumn<String> fingerprint = GeneratedColumn<String>(
    'fingerprint',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timestampMsMeta = const VerificationMeta(
    'timestampMs',
  );
  @override
  late final GeneratedColumn<int> timestampMs = GeneratedColumn<int>(
    'timestamp_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    claimedName,
    remoteIp,
    fingerprint,
    reason,
    timestampMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rejected_attempts';
  @override
  VerificationContext validateIntegrity(
    Insertable<RejectedAttempt> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('claimed_name')) {
      context.handle(
        _claimedNameMeta,
        claimedName.isAcceptableOrUnknown(
          data['claimed_name']!,
          _claimedNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_claimedNameMeta);
    }
    if (data.containsKey('remote_ip')) {
      context.handle(
        _remoteIpMeta,
        remoteIp.isAcceptableOrUnknown(data['remote_ip']!, _remoteIpMeta),
      );
    } else if (isInserting) {
      context.missing(_remoteIpMeta);
    }
    if (data.containsKey('fingerprint')) {
      context.handle(
        _fingerprintMeta,
        fingerprint.isAcceptableOrUnknown(
          data['fingerprint']!,
          _fingerprintMeta,
        ),
      );
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    if (data.containsKey('timestamp_ms')) {
      context.handle(
        _timestampMsMeta,
        timestampMs.isAcceptableOrUnknown(
          data['timestamp_ms']!,
          _timestampMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_timestampMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RejectedAttempt map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RejectedAttempt(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      claimedName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}claimed_name'],
      )!,
      remoteIp: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_ip'],
      )!,
      fingerprint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fingerprint'],
      ),
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
      timestampMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp_ms'],
      )!,
    );
  }

  @override
  $RejectedAttemptsTable createAlias(String alias) {
    return $RejectedAttemptsTable(attachedDatabase, alias);
  }
}

class RejectedAttempt extends DataClass implements Insertable<RejectedAttempt> {
  final int id;
  final String claimedName;
  final String remoteIp;
  final String? fingerprint;
  final String reason;
  final int timestampMs;
  const RejectedAttempt({
    required this.id,
    required this.claimedName,
    required this.remoteIp,
    this.fingerprint,
    required this.reason,
    required this.timestampMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['claimed_name'] = Variable<String>(claimedName);
    map['remote_ip'] = Variable<String>(remoteIp);
    if (!nullToAbsent || fingerprint != null) {
      map['fingerprint'] = Variable<String>(fingerprint);
    }
    map['reason'] = Variable<String>(reason);
    map['timestamp_ms'] = Variable<int>(timestampMs);
    return map;
  }

  RejectedAttemptsCompanion toCompanion(bool nullToAbsent) {
    return RejectedAttemptsCompanion(
      id: Value(id),
      claimedName: Value(claimedName),
      remoteIp: Value(remoteIp),
      fingerprint: fingerprint == null && nullToAbsent
          ? const Value.absent()
          : Value(fingerprint),
      reason: Value(reason),
      timestampMs: Value(timestampMs),
    );
  }

  factory RejectedAttempt.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RejectedAttempt(
      id: serializer.fromJson<int>(json['id']),
      claimedName: serializer.fromJson<String>(json['claimedName']),
      remoteIp: serializer.fromJson<String>(json['remoteIp']),
      fingerprint: serializer.fromJson<String?>(json['fingerprint']),
      reason: serializer.fromJson<String>(json['reason']),
      timestampMs: serializer.fromJson<int>(json['timestampMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'claimedName': serializer.toJson<String>(claimedName),
      'remoteIp': serializer.toJson<String>(remoteIp),
      'fingerprint': serializer.toJson<String?>(fingerprint),
      'reason': serializer.toJson<String>(reason),
      'timestampMs': serializer.toJson<int>(timestampMs),
    };
  }

  RejectedAttempt copyWith({
    int? id,
    String? claimedName,
    String? remoteIp,
    Value<String?> fingerprint = const Value.absent(),
    String? reason,
    int? timestampMs,
  }) => RejectedAttempt(
    id: id ?? this.id,
    claimedName: claimedName ?? this.claimedName,
    remoteIp: remoteIp ?? this.remoteIp,
    fingerprint: fingerprint.present ? fingerprint.value : this.fingerprint,
    reason: reason ?? this.reason,
    timestampMs: timestampMs ?? this.timestampMs,
  );
  RejectedAttempt copyWithCompanion(RejectedAttemptsCompanion data) {
    return RejectedAttempt(
      id: data.id.present ? data.id.value : this.id,
      claimedName: data.claimedName.present
          ? data.claimedName.value
          : this.claimedName,
      remoteIp: data.remoteIp.present ? data.remoteIp.value : this.remoteIp,
      fingerprint: data.fingerprint.present
          ? data.fingerprint.value
          : this.fingerprint,
      reason: data.reason.present ? data.reason.value : this.reason,
      timestampMs: data.timestampMs.present
          ? data.timestampMs.value
          : this.timestampMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RejectedAttempt(')
          ..write('id: $id, ')
          ..write('claimedName: $claimedName, ')
          ..write('remoteIp: $remoteIp, ')
          ..write('fingerprint: $fingerprint, ')
          ..write('reason: $reason, ')
          ..write('timestampMs: $timestampMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, claimedName, remoteIp, fingerprint, reason, timestampMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RejectedAttempt &&
          other.id == this.id &&
          other.claimedName == this.claimedName &&
          other.remoteIp == this.remoteIp &&
          other.fingerprint == this.fingerprint &&
          other.reason == this.reason &&
          other.timestampMs == this.timestampMs);
}

class RejectedAttemptsCompanion extends UpdateCompanion<RejectedAttempt> {
  final Value<int> id;
  final Value<String> claimedName;
  final Value<String> remoteIp;
  final Value<String?> fingerprint;
  final Value<String> reason;
  final Value<int> timestampMs;
  const RejectedAttemptsCompanion({
    this.id = const Value.absent(),
    this.claimedName = const Value.absent(),
    this.remoteIp = const Value.absent(),
    this.fingerprint = const Value.absent(),
    this.reason = const Value.absent(),
    this.timestampMs = const Value.absent(),
  });
  RejectedAttemptsCompanion.insert({
    this.id = const Value.absent(),
    required String claimedName,
    required String remoteIp,
    this.fingerprint = const Value.absent(),
    required String reason,
    required int timestampMs,
  }) : claimedName = Value(claimedName),
       remoteIp = Value(remoteIp),
       reason = Value(reason),
       timestampMs = Value(timestampMs);
  static Insertable<RejectedAttempt> custom({
    Expression<int>? id,
    Expression<String>? claimedName,
    Expression<String>? remoteIp,
    Expression<String>? fingerprint,
    Expression<String>? reason,
    Expression<int>? timestampMs,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (claimedName != null) 'claimed_name': claimedName,
      if (remoteIp != null) 'remote_ip': remoteIp,
      if (fingerprint != null) 'fingerprint': fingerprint,
      if (reason != null) 'reason': reason,
      if (timestampMs != null) 'timestamp_ms': timestampMs,
    });
  }

  RejectedAttemptsCompanion copyWith({
    Value<int>? id,
    Value<String>? claimedName,
    Value<String>? remoteIp,
    Value<String?>? fingerprint,
    Value<String>? reason,
    Value<int>? timestampMs,
  }) {
    return RejectedAttemptsCompanion(
      id: id ?? this.id,
      claimedName: claimedName ?? this.claimedName,
      remoteIp: remoteIp ?? this.remoteIp,
      fingerprint: fingerprint ?? this.fingerprint,
      reason: reason ?? this.reason,
      timestampMs: timestampMs ?? this.timestampMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (claimedName.present) {
      map['claimed_name'] = Variable<String>(claimedName.value);
    }
    if (remoteIp.present) {
      map['remote_ip'] = Variable<String>(remoteIp.value);
    }
    if (fingerprint.present) {
      map['fingerprint'] = Variable<String>(fingerprint.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (timestampMs.present) {
      map['timestamp_ms'] = Variable<int>(timestampMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RejectedAttemptsCompanion(')
          ..write('id: $id, ')
          ..write('claimedName: $claimedName, ')
          ..write('remoteIp: $remoteIp, ')
          ..write('fingerprint: $fingerprint, ')
          ..write('reason: $reason, ')
          ..write('timestampMs: $timestampMs')
          ..write(')'))
        .toString();
  }
}

class $DiagnosticEventsTable extends DiagnosticEvents
    with TableInfo<$DiagnosticEventsTable, DiagnosticEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DiagnosticEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _messageMeta = const VerificationMeta(
    'message',
  );
  @override
  late final GeneratedColumn<String> message = GeneratedColumn<String>(
    'message',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _detailMeta = const VerificationMeta('detail');
  @override
  late final GeneratedColumn<String> detail = GeneratedColumn<String>(
    'detail',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timestampMsMeta = const VerificationMeta(
    'timestampMs',
  );
  @override
  late final GeneratedColumn<int> timestampMs = GeneratedColumn<int>(
    'timestamp_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    category,
    message,
    detail,
    timestampMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'diagnostic_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<DiagnosticEvent> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('message')) {
      context.handle(
        _messageMeta,
        message.isAcceptableOrUnknown(data['message']!, _messageMeta),
      );
    } else if (isInserting) {
      context.missing(_messageMeta);
    }
    if (data.containsKey('detail')) {
      context.handle(
        _detailMeta,
        detail.isAcceptableOrUnknown(data['detail']!, _detailMeta),
      );
    }
    if (data.containsKey('timestamp_ms')) {
      context.handle(
        _timestampMsMeta,
        timestampMs.isAcceptableOrUnknown(
          data['timestamp_ms']!,
          _timestampMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_timestampMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DiagnosticEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DiagnosticEvent(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      message: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}message'],
      )!,
      detail: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}detail'],
      ),
      timestampMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp_ms'],
      )!,
    );
  }

  @override
  $DiagnosticEventsTable createAlias(String alias) {
    return $DiagnosticEventsTable(attachedDatabase, alias);
  }
}

class DiagnosticEvent extends DataClass implements Insertable<DiagnosticEvent> {
  final int id;
  final String category;
  final String message;
  final String? detail;
  final int timestampMs;
  const DiagnosticEvent({
    required this.id,
    required this.category,
    required this.message,
    this.detail,
    required this.timestampMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['category'] = Variable<String>(category);
    map['message'] = Variable<String>(message);
    if (!nullToAbsent || detail != null) {
      map['detail'] = Variable<String>(detail);
    }
    map['timestamp_ms'] = Variable<int>(timestampMs);
    return map;
  }

  DiagnosticEventsCompanion toCompanion(bool nullToAbsent) {
    return DiagnosticEventsCompanion(
      id: Value(id),
      category: Value(category),
      message: Value(message),
      detail: detail == null && nullToAbsent
          ? const Value.absent()
          : Value(detail),
      timestampMs: Value(timestampMs),
    );
  }

  factory DiagnosticEvent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DiagnosticEvent(
      id: serializer.fromJson<int>(json['id']),
      category: serializer.fromJson<String>(json['category']),
      message: serializer.fromJson<String>(json['message']),
      detail: serializer.fromJson<String?>(json['detail']),
      timestampMs: serializer.fromJson<int>(json['timestampMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'category': serializer.toJson<String>(category),
      'message': serializer.toJson<String>(message),
      'detail': serializer.toJson<String?>(detail),
      'timestampMs': serializer.toJson<int>(timestampMs),
    };
  }

  DiagnosticEvent copyWith({
    int? id,
    String? category,
    String? message,
    Value<String?> detail = const Value.absent(),
    int? timestampMs,
  }) => DiagnosticEvent(
    id: id ?? this.id,
    category: category ?? this.category,
    message: message ?? this.message,
    detail: detail.present ? detail.value : this.detail,
    timestampMs: timestampMs ?? this.timestampMs,
  );
  DiagnosticEvent copyWithCompanion(DiagnosticEventsCompanion data) {
    return DiagnosticEvent(
      id: data.id.present ? data.id.value : this.id,
      category: data.category.present ? data.category.value : this.category,
      message: data.message.present ? data.message.value : this.message,
      detail: data.detail.present ? data.detail.value : this.detail,
      timestampMs: data.timestampMs.present
          ? data.timestampMs.value
          : this.timestampMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DiagnosticEvent(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('message: $message, ')
          ..write('detail: $detail, ')
          ..write('timestampMs: $timestampMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, category, message, detail, timestampMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DiagnosticEvent &&
          other.id == this.id &&
          other.category == this.category &&
          other.message == this.message &&
          other.detail == this.detail &&
          other.timestampMs == this.timestampMs);
}

class DiagnosticEventsCompanion extends UpdateCompanion<DiagnosticEvent> {
  final Value<int> id;
  final Value<String> category;
  final Value<String> message;
  final Value<String?> detail;
  final Value<int> timestampMs;
  const DiagnosticEventsCompanion({
    this.id = const Value.absent(),
    this.category = const Value.absent(),
    this.message = const Value.absent(),
    this.detail = const Value.absent(),
    this.timestampMs = const Value.absent(),
  });
  DiagnosticEventsCompanion.insert({
    this.id = const Value.absent(),
    required String category,
    required String message,
    this.detail = const Value.absent(),
    required int timestampMs,
  }) : category = Value(category),
       message = Value(message),
       timestampMs = Value(timestampMs);
  static Insertable<DiagnosticEvent> custom({
    Expression<int>? id,
    Expression<String>? category,
    Expression<String>? message,
    Expression<String>? detail,
    Expression<int>? timestampMs,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (category != null) 'category': category,
      if (message != null) 'message': message,
      if (detail != null) 'detail': detail,
      if (timestampMs != null) 'timestamp_ms': timestampMs,
    });
  }

  DiagnosticEventsCompanion copyWith({
    Value<int>? id,
    Value<String>? category,
    Value<String>? message,
    Value<String?>? detail,
    Value<int>? timestampMs,
  }) {
    return DiagnosticEventsCompanion(
      id: id ?? this.id,
      category: category ?? this.category,
      message: message ?? this.message,
      detail: detail ?? this.detail,
      timestampMs: timestampMs ?? this.timestampMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (message.present) {
      map['message'] = Variable<String>(message.value);
    }
    if (detail.present) {
      map['detail'] = Variable<String>(detail.value);
    }
    if (timestampMs.present) {
      map['timestamp_ms'] = Variable<int>(timestampMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DiagnosticEventsCompanion(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('message: $message, ')
          ..write('detail: $detail, ')
          ..write('timestampMs: $timestampMs')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSetting(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSetting extends DataClass implements Insertable<AppSetting> {
  final String key;
  final String value;
  const AppSetting({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(key: Value(key), value: Value(value));
  }

  factory AppSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSetting(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  AppSetting copyWith({String? key, String? value}) =>
      AppSetting(key: key ?? this.key, value: value ?? this.value);
  AppSetting copyWithCompanion(AppSettingsCompanion data) {
    return AppSetting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSetting(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSetting &&
          other.key == this.key &&
          other.value == this.value);
}

class AppSettingsCompanion extends UpdateCompanion<AppSetting> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppSetting> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $NotesTable notes = $NotesTable(this);
  late final $SyncOpsTable syncOps = $SyncOpsTable(this);
  late final $PeersTable peers = $PeersTable(this);
  late final $FileTransfersTable fileTransfers = $FileTransfersTable(this);
  late final $RejectedAttemptsTable rejectedAttempts = $RejectedAttemptsTable(
    this,
  );
  late final $DiagnosticEventsTable diagnosticEvents = $DiagnosticEventsTable(
    this,
  );
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    notes,
    syncOps,
    peers,
    fileTransfers,
    rejectedAttempts,
    diagnosticEvents,
    appSettings,
  ];
}

typedef $$NotesTableCreateCompanionBuilder =
    NotesCompanion Function({
      required String id,
      Value<String> title,
      Value<String> body,
      Value<bool> deleted,
      required String hlc,
      required int updatedAtMs,
      required String originDeviceId,
      Value<String?> conflictOfId,
      Value<int> rowid,
    });
typedef $$NotesTableUpdateCompanionBuilder =
    NotesCompanion Function({
      Value<String> id,
      Value<String> title,
      Value<String> body,
      Value<bool> deleted,
      Value<String> hlc,
      Value<int> updatedAtMs,
      Value<String> originDeviceId,
      Value<String?> conflictOfId,
      Value<int> rowid,
    });

class $$NotesTableFilterComposer extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originDeviceId => $composableBuilder(
    column: $table.originDeviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get conflictOfId => $composableBuilder(
    column: $table.conflictOfId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$NotesTableOrderingComposer
    extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get deleted => $composableBuilder(
    column: $table.deleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originDeviceId => $composableBuilder(
    column: $table.originDeviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get conflictOfId => $composableBuilder(
    column: $table.conflictOfId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<bool> get deleted =>
      $composableBuilder(column: $table.deleted, builder: (column) => column);

  GeneratedColumn<String> get hlc =>
      $composableBuilder(column: $table.hlc, builder: (column) => column);

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get originDeviceId => $composableBuilder(
    column: $table.originDeviceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get conflictOfId => $composableBuilder(
    column: $table.conflictOfId,
    builder: (column) => column,
  );
}

class $$NotesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NotesTable,
          Note,
          $$NotesTableFilterComposer,
          $$NotesTableOrderingComposer,
          $$NotesTableAnnotationComposer,
          $$NotesTableCreateCompanionBuilder,
          $$NotesTableUpdateCompanionBuilder,
          (Note, BaseReferences<_$AppDatabase, $NotesTable, Note>),
          Note,
          PrefetchHooks Function()
        > {
  $$NotesTableTableManager(_$AppDatabase db, $NotesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                Value<String> hlc = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<String> originDeviceId = const Value.absent(),
                Value<String?> conflictOfId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotesCompanion(
                id: id,
                title: title,
                body: body,
                deleted: deleted,
                hlc: hlc,
                updatedAtMs: updatedAtMs,
                originDeviceId: originDeviceId,
                conflictOfId: conflictOfId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String> title = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<bool> deleted = const Value.absent(),
                required String hlc,
                required int updatedAtMs,
                required String originDeviceId,
                Value<String?> conflictOfId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotesCompanion.insert(
                id: id,
                title: title,
                body: body,
                deleted: deleted,
                hlc: hlc,
                updatedAtMs: updatedAtMs,
                originDeviceId: originDeviceId,
                conflictOfId: conflictOfId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$NotesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NotesTable,
      Note,
      $$NotesTableFilterComposer,
      $$NotesTableOrderingComposer,
      $$NotesTableAnnotationComposer,
      $$NotesTableCreateCompanionBuilder,
      $$NotesTableUpdateCompanionBuilder,
      (Note, BaseReferences<_$AppDatabase, $NotesTable, Note>),
      Note,
      PrefetchHooks Function()
    >;
typedef $$SyncOpsTableCreateCompanionBuilder =
    SyncOpsCompanion Function({
      required String opId,
      required String originDeviceId,
      required int seq,
      required String entityType,
      required String entityId,
      required String action,
      required String hlc,
      required String payloadJson,
      required int createdAtMs,
      Value<int> rowid,
    });
typedef $$SyncOpsTableUpdateCompanionBuilder =
    SyncOpsCompanion Function({
      Value<String> opId,
      Value<String> originDeviceId,
      Value<int> seq,
      Value<String> entityType,
      Value<String> entityId,
      Value<String> action,
      Value<String> hlc,
      Value<String> payloadJson,
      Value<int> createdAtMs,
      Value<int> rowid,
    });

class $$SyncOpsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncOpsTable> {
  $$SyncOpsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originDeviceId => $composableBuilder(
    column: $table.originDeviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncOpsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncOpsTable> {
  $$SyncOpsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get opId => $composableBuilder(
    column: $table.opId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originDeviceId => $composableBuilder(
    column: $table.originDeviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seq => $composableBuilder(
    column: $table.seq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityId => $composableBuilder(
    column: $table.entityId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hlc => $composableBuilder(
    column: $table.hlc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncOpsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncOpsTable> {
  $$SyncOpsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get opId =>
      $composableBuilder(column: $table.opId, builder: (column) => column);

  GeneratedColumn<String> get originDeviceId => $composableBuilder(
    column: $table.originDeviceId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get seq =>
      $composableBuilder(column: $table.seq, builder: (column) => column);

  GeneratedColumn<String> get entityType => $composableBuilder(
    column: $table.entityType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entityId =>
      $composableBuilder(column: $table.entityId, builder: (column) => column);

  GeneratedColumn<String> get action =>
      $composableBuilder(column: $table.action, builder: (column) => column);

  GeneratedColumn<String> get hlc =>
      $composableBuilder(column: $table.hlc, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );
}

class $$SyncOpsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncOpsTable,
          SyncOp,
          $$SyncOpsTableFilterComposer,
          $$SyncOpsTableOrderingComposer,
          $$SyncOpsTableAnnotationComposer,
          $$SyncOpsTableCreateCompanionBuilder,
          $$SyncOpsTableUpdateCompanionBuilder,
          (SyncOp, BaseReferences<_$AppDatabase, $SyncOpsTable, SyncOp>),
          SyncOp,
          PrefetchHooks Function()
        > {
  $$SyncOpsTableTableManager(_$AppDatabase db, $SyncOpsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncOpsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncOpsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncOpsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> opId = const Value.absent(),
                Value<String> originDeviceId = const Value.absent(),
                Value<int> seq = const Value.absent(),
                Value<String> entityType = const Value.absent(),
                Value<String> entityId = const Value.absent(),
                Value<String> action = const Value.absent(),
                Value<String> hlc = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncOpsCompanion(
                opId: opId,
                originDeviceId: originDeviceId,
                seq: seq,
                entityType: entityType,
                entityId: entityId,
                action: action,
                hlc: hlc,
                payloadJson: payloadJson,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String opId,
                required String originDeviceId,
                required int seq,
                required String entityType,
                required String entityId,
                required String action,
                required String hlc,
                required String payloadJson,
                required int createdAtMs,
                Value<int> rowid = const Value.absent(),
              }) => SyncOpsCompanion.insert(
                opId: opId,
                originDeviceId: originDeviceId,
                seq: seq,
                entityType: entityType,
                entityId: entityId,
                action: action,
                hlc: hlc,
                payloadJson: payloadJson,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncOpsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncOpsTable,
      SyncOp,
      $$SyncOpsTableFilterComposer,
      $$SyncOpsTableOrderingComposer,
      $$SyncOpsTableAnnotationComposer,
      $$SyncOpsTableCreateCompanionBuilder,
      $$SyncOpsTableUpdateCompanionBuilder,
      (SyncOp, BaseReferences<_$AppDatabase, $SyncOpsTable, SyncOp>),
      SyncOp,
      PrefetchHooks Function()
    >;
typedef $$PeersTableCreateCompanionBuilder =
    PeersCompanion Function({
      required String deviceId,
      required String name,
      required String deviceType,
      required String certFingerprint,
      Value<String?> lastKnownIp,
      Value<String?> tailscaleIp,
      Value<int> lastKnownPort,
      Value<String?> lastInterface,
      Value<String?> lastEpochId,
      Value<int> lastAckedSeq,
      Value<int> highestProtoVersion,
      Value<bool> autoAcceptFiles,
      required int pairedAtMs,
      Value<int?> lastSeenMs,
      Value<int> rowid,
    });
typedef $$PeersTableUpdateCompanionBuilder =
    PeersCompanion Function({
      Value<String> deviceId,
      Value<String> name,
      Value<String> deviceType,
      Value<String> certFingerprint,
      Value<String?> lastKnownIp,
      Value<String?> tailscaleIp,
      Value<int> lastKnownPort,
      Value<String?> lastInterface,
      Value<String?> lastEpochId,
      Value<int> lastAckedSeq,
      Value<int> highestProtoVersion,
      Value<bool> autoAcceptFiles,
      Value<int> pairedAtMs,
      Value<int?> lastSeenMs,
      Value<int> rowid,
    });

class $$PeersTableFilterComposer extends Composer<_$AppDatabase, $PeersTable> {
  $$PeersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceType => $composableBuilder(
    column: $table.deviceType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get certFingerprint => $composableBuilder(
    column: $table.certFingerprint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastKnownIp => $composableBuilder(
    column: $table.lastKnownIp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tailscaleIp => $composableBuilder(
    column: $table.tailscaleIp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastKnownPort => $composableBuilder(
    column: $table.lastKnownPort,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastInterface => $composableBuilder(
    column: $table.lastInterface,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastEpochId => $composableBuilder(
    column: $table.lastEpochId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastAckedSeq => $composableBuilder(
    column: $table.lastAckedSeq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get highestProtoVersion => $composableBuilder(
    column: $table.highestProtoVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get autoAcceptFiles => $composableBuilder(
    column: $table.autoAcceptFiles,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pairedAtMs => $composableBuilder(
    column: $table.pairedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSeenMs => $composableBuilder(
    column: $table.lastSeenMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PeersTableOrderingComposer
    extends Composer<_$AppDatabase, $PeersTable> {
  $$PeersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceType => $composableBuilder(
    column: $table.deviceType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get certFingerprint => $composableBuilder(
    column: $table.certFingerprint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastKnownIp => $composableBuilder(
    column: $table.lastKnownIp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tailscaleIp => $composableBuilder(
    column: $table.tailscaleIp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastKnownPort => $composableBuilder(
    column: $table.lastKnownPort,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastInterface => $composableBuilder(
    column: $table.lastInterface,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastEpochId => $composableBuilder(
    column: $table.lastEpochId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastAckedSeq => $composableBuilder(
    column: $table.lastAckedSeq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get highestProtoVersion => $composableBuilder(
    column: $table.highestProtoVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get autoAcceptFiles => $composableBuilder(
    column: $table.autoAcceptFiles,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pairedAtMs => $composableBuilder(
    column: $table.pairedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSeenMs => $composableBuilder(
    column: $table.lastSeenMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PeersTableAnnotationComposer
    extends Composer<_$AppDatabase, $PeersTable> {
  $$PeersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get deviceType => $composableBuilder(
    column: $table.deviceType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get certFingerprint => $composableBuilder(
    column: $table.certFingerprint,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastKnownIp => $composableBuilder(
    column: $table.lastKnownIp,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tailscaleIp => $composableBuilder(
    column: $table.tailscaleIp,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastKnownPort => $composableBuilder(
    column: $table.lastKnownPort,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastInterface => $composableBuilder(
    column: $table.lastInterface,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastEpochId => $composableBuilder(
    column: $table.lastEpochId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastAckedSeq => $composableBuilder(
    column: $table.lastAckedSeq,
    builder: (column) => column,
  );

  GeneratedColumn<int> get highestProtoVersion => $composableBuilder(
    column: $table.highestProtoVersion,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get autoAcceptFiles => $composableBuilder(
    column: $table.autoAcceptFiles,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pairedAtMs => $composableBuilder(
    column: $table.pairedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastSeenMs => $composableBuilder(
    column: $table.lastSeenMs,
    builder: (column) => column,
  );
}

class $$PeersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PeersTable,
          Peer,
          $$PeersTableFilterComposer,
          $$PeersTableOrderingComposer,
          $$PeersTableAnnotationComposer,
          $$PeersTableCreateCompanionBuilder,
          $$PeersTableUpdateCompanionBuilder,
          (Peer, BaseReferences<_$AppDatabase, $PeersTable, Peer>),
          Peer,
          PrefetchHooks Function()
        > {
  $$PeersTableTableManager(_$AppDatabase db, $PeersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PeersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PeersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PeersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> deviceId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> deviceType = const Value.absent(),
                Value<String> certFingerprint = const Value.absent(),
                Value<String?> lastKnownIp = const Value.absent(),
                Value<String?> tailscaleIp = const Value.absent(),
                Value<int> lastKnownPort = const Value.absent(),
                Value<String?> lastInterface = const Value.absent(),
                Value<String?> lastEpochId = const Value.absent(),
                Value<int> lastAckedSeq = const Value.absent(),
                Value<int> highestProtoVersion = const Value.absent(),
                Value<bool> autoAcceptFiles = const Value.absent(),
                Value<int> pairedAtMs = const Value.absent(),
                Value<int?> lastSeenMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PeersCompanion(
                deviceId: deviceId,
                name: name,
                deviceType: deviceType,
                certFingerprint: certFingerprint,
                lastKnownIp: lastKnownIp,
                tailscaleIp: tailscaleIp,
                lastKnownPort: lastKnownPort,
                lastInterface: lastInterface,
                lastEpochId: lastEpochId,
                lastAckedSeq: lastAckedSeq,
                highestProtoVersion: highestProtoVersion,
                autoAcceptFiles: autoAcceptFiles,
                pairedAtMs: pairedAtMs,
                lastSeenMs: lastSeenMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String deviceId,
                required String name,
                required String deviceType,
                required String certFingerprint,
                Value<String?> lastKnownIp = const Value.absent(),
                Value<String?> tailscaleIp = const Value.absent(),
                Value<int> lastKnownPort = const Value.absent(),
                Value<String?> lastInterface = const Value.absent(),
                Value<String?> lastEpochId = const Value.absent(),
                Value<int> lastAckedSeq = const Value.absent(),
                Value<int> highestProtoVersion = const Value.absent(),
                Value<bool> autoAcceptFiles = const Value.absent(),
                required int pairedAtMs,
                Value<int?> lastSeenMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PeersCompanion.insert(
                deviceId: deviceId,
                name: name,
                deviceType: deviceType,
                certFingerprint: certFingerprint,
                lastKnownIp: lastKnownIp,
                tailscaleIp: tailscaleIp,
                lastKnownPort: lastKnownPort,
                lastInterface: lastInterface,
                lastEpochId: lastEpochId,
                lastAckedSeq: lastAckedSeq,
                highestProtoVersion: highestProtoVersion,
                autoAcceptFiles: autoAcceptFiles,
                pairedAtMs: pairedAtMs,
                lastSeenMs: lastSeenMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PeersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PeersTable,
      Peer,
      $$PeersTableFilterComposer,
      $$PeersTableOrderingComposer,
      $$PeersTableAnnotationComposer,
      $$PeersTableCreateCompanionBuilder,
      $$PeersTableUpdateCompanionBuilder,
      (Peer, BaseReferences<_$AppDatabase, $PeersTable, Peer>),
      Peer,
      PrefetchHooks Function()
    >;
typedef $$FileTransfersTableCreateCompanionBuilder =
    FileTransfersCompanion Function({
      required String transferId,
      required String peerDeviceId,
      required String peerName,
      required String direction,
      required String fileName,
      required String localPath,
      required int totalBytes,
      Value<int> transferredBytes,
      Value<String?> sha256Hex,
      required String status,
      Value<String?> errorMessage,
      required int createdAtMs,
      Value<int?> completedAtMs,
      Value<int> rowid,
    });
typedef $$FileTransfersTableUpdateCompanionBuilder =
    FileTransfersCompanion Function({
      Value<String> transferId,
      Value<String> peerDeviceId,
      Value<String> peerName,
      Value<String> direction,
      Value<String> fileName,
      Value<String> localPath,
      Value<int> totalBytes,
      Value<int> transferredBytes,
      Value<String?> sha256Hex,
      Value<String> status,
      Value<String?> errorMessage,
      Value<int> createdAtMs,
      Value<int?> completedAtMs,
      Value<int> rowid,
    });

class $$FileTransfersTableFilterComposer
    extends Composer<_$AppDatabase, $FileTransfersTable> {
  $$FileTransfersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get transferId => $composableBuilder(
    column: $table.transferId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get peerDeviceId => $composableBuilder(
    column: $table.peerDeviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get peerName => $composableBuilder(
    column: $table.peerName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get transferredBytes => $composableBuilder(
    column: $table.transferredBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sha256Hex => $composableBuilder(
    column: $table.sha256Hex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get completedAtMs => $composableBuilder(
    column: $table.completedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FileTransfersTableOrderingComposer
    extends Composer<_$AppDatabase, $FileTransfersTable> {
  $$FileTransfersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get transferId => $composableBuilder(
    column: $table.transferId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get peerDeviceId => $composableBuilder(
    column: $table.peerDeviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get peerName => $composableBuilder(
    column: $table.peerName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get direction => $composableBuilder(
    column: $table.direction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get transferredBytes => $composableBuilder(
    column: $table.transferredBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sha256Hex => $composableBuilder(
    column: $table.sha256Hex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get completedAtMs => $composableBuilder(
    column: $table.completedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FileTransfersTableAnnotationComposer
    extends Composer<_$AppDatabase, $FileTransfersTable> {
  $$FileTransfersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get transferId => $composableBuilder(
    column: $table.transferId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get peerDeviceId => $composableBuilder(
    column: $table.peerDeviceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get peerName =>
      $composableBuilder(column: $table.peerName, builder: (column) => column);

  GeneratedColumn<String> get direction =>
      $composableBuilder(column: $table.direction, builder: (column) => column);

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get transferredBytes => $composableBuilder(
    column: $table.transferredBytes,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sha256Hex =>
      $composableBuilder(column: $table.sha256Hex, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get completedAtMs => $composableBuilder(
    column: $table.completedAtMs,
    builder: (column) => column,
  );
}

class $$FileTransfersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FileTransfersTable,
          FileTransfer,
          $$FileTransfersTableFilterComposer,
          $$FileTransfersTableOrderingComposer,
          $$FileTransfersTableAnnotationComposer,
          $$FileTransfersTableCreateCompanionBuilder,
          $$FileTransfersTableUpdateCompanionBuilder,
          (
            FileTransfer,
            BaseReferences<_$AppDatabase, $FileTransfersTable, FileTransfer>,
          ),
          FileTransfer,
          PrefetchHooks Function()
        > {
  $$FileTransfersTableTableManager(_$AppDatabase db, $FileTransfersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FileTransfersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FileTransfersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FileTransfersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> transferId = const Value.absent(),
                Value<String> peerDeviceId = const Value.absent(),
                Value<String> peerName = const Value.absent(),
                Value<String> direction = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<String> localPath = const Value.absent(),
                Value<int> totalBytes = const Value.absent(),
                Value<int> transferredBytes = const Value.absent(),
                Value<String?> sha256Hex = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int?> completedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FileTransfersCompanion(
                transferId: transferId,
                peerDeviceId: peerDeviceId,
                peerName: peerName,
                direction: direction,
                fileName: fileName,
                localPath: localPath,
                totalBytes: totalBytes,
                transferredBytes: transferredBytes,
                sha256Hex: sha256Hex,
                status: status,
                errorMessage: errorMessage,
                createdAtMs: createdAtMs,
                completedAtMs: completedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String transferId,
                required String peerDeviceId,
                required String peerName,
                required String direction,
                required String fileName,
                required String localPath,
                required int totalBytes,
                Value<int> transferredBytes = const Value.absent(),
                Value<String?> sha256Hex = const Value.absent(),
                required String status,
                Value<String?> errorMessage = const Value.absent(),
                required int createdAtMs,
                Value<int?> completedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FileTransfersCompanion.insert(
                transferId: transferId,
                peerDeviceId: peerDeviceId,
                peerName: peerName,
                direction: direction,
                fileName: fileName,
                localPath: localPath,
                totalBytes: totalBytes,
                transferredBytes: transferredBytes,
                sha256Hex: sha256Hex,
                status: status,
                errorMessage: errorMessage,
                createdAtMs: createdAtMs,
                completedAtMs: completedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$FileTransfersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FileTransfersTable,
      FileTransfer,
      $$FileTransfersTableFilterComposer,
      $$FileTransfersTableOrderingComposer,
      $$FileTransfersTableAnnotationComposer,
      $$FileTransfersTableCreateCompanionBuilder,
      $$FileTransfersTableUpdateCompanionBuilder,
      (
        FileTransfer,
        BaseReferences<_$AppDatabase, $FileTransfersTable, FileTransfer>,
      ),
      FileTransfer,
      PrefetchHooks Function()
    >;
typedef $$RejectedAttemptsTableCreateCompanionBuilder =
    RejectedAttemptsCompanion Function({
      Value<int> id,
      required String claimedName,
      required String remoteIp,
      Value<String?> fingerprint,
      required String reason,
      required int timestampMs,
    });
typedef $$RejectedAttemptsTableUpdateCompanionBuilder =
    RejectedAttemptsCompanion Function({
      Value<int> id,
      Value<String> claimedName,
      Value<String> remoteIp,
      Value<String?> fingerprint,
      Value<String> reason,
      Value<int> timestampMs,
    });

class $$RejectedAttemptsTableFilterComposer
    extends Composer<_$AppDatabase, $RejectedAttemptsTable> {
  $$RejectedAttemptsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get claimedName => $composableBuilder(
    column: $table.claimedName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteIp => $composableBuilder(
    column: $table.remoteIp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RejectedAttemptsTableOrderingComposer
    extends Composer<_$AppDatabase, $RejectedAttemptsTable> {
  $$RejectedAttemptsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get claimedName => $composableBuilder(
    column: $table.claimedName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteIp => $composableBuilder(
    column: $table.remoteIp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RejectedAttemptsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RejectedAttemptsTable> {
  $$RejectedAttemptsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get claimedName => $composableBuilder(
    column: $table.claimedName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remoteIp =>
      $composableBuilder(column: $table.remoteIp, builder: (column) => column);

  GeneratedColumn<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => column,
  );

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => column,
  );
}

class $$RejectedAttemptsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RejectedAttemptsTable,
          RejectedAttempt,
          $$RejectedAttemptsTableFilterComposer,
          $$RejectedAttemptsTableOrderingComposer,
          $$RejectedAttemptsTableAnnotationComposer,
          $$RejectedAttemptsTableCreateCompanionBuilder,
          $$RejectedAttemptsTableUpdateCompanionBuilder,
          (
            RejectedAttempt,
            BaseReferences<
              _$AppDatabase,
              $RejectedAttemptsTable,
              RejectedAttempt
            >,
          ),
          RejectedAttempt,
          PrefetchHooks Function()
        > {
  $$RejectedAttemptsTableTableManager(
    _$AppDatabase db,
    $RejectedAttemptsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RejectedAttemptsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RejectedAttemptsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RejectedAttemptsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> claimedName = const Value.absent(),
                Value<String> remoteIp = const Value.absent(),
                Value<String?> fingerprint = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<int> timestampMs = const Value.absent(),
              }) => RejectedAttemptsCompanion(
                id: id,
                claimedName: claimedName,
                remoteIp: remoteIp,
                fingerprint: fingerprint,
                reason: reason,
                timestampMs: timestampMs,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String claimedName,
                required String remoteIp,
                Value<String?> fingerprint = const Value.absent(),
                required String reason,
                required int timestampMs,
              }) => RejectedAttemptsCompanion.insert(
                id: id,
                claimedName: claimedName,
                remoteIp: remoteIp,
                fingerprint: fingerprint,
                reason: reason,
                timestampMs: timestampMs,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RejectedAttemptsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RejectedAttemptsTable,
      RejectedAttempt,
      $$RejectedAttemptsTableFilterComposer,
      $$RejectedAttemptsTableOrderingComposer,
      $$RejectedAttemptsTableAnnotationComposer,
      $$RejectedAttemptsTableCreateCompanionBuilder,
      $$RejectedAttemptsTableUpdateCompanionBuilder,
      (
        RejectedAttempt,
        BaseReferences<_$AppDatabase, $RejectedAttemptsTable, RejectedAttempt>,
      ),
      RejectedAttempt,
      PrefetchHooks Function()
    >;
typedef $$DiagnosticEventsTableCreateCompanionBuilder =
    DiagnosticEventsCompanion Function({
      Value<int> id,
      required String category,
      required String message,
      Value<String?> detail,
      required int timestampMs,
    });
typedef $$DiagnosticEventsTableUpdateCompanionBuilder =
    DiagnosticEventsCompanion Function({
      Value<int> id,
      Value<String> category,
      Value<String> message,
      Value<String?> detail,
      Value<int> timestampMs,
    });

class $$DiagnosticEventsTableFilterComposer
    extends Composer<_$AppDatabase, $DiagnosticEventsTable> {
  $$DiagnosticEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get message => $composableBuilder(
    column: $table.message,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get detail => $composableBuilder(
    column: $table.detail,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DiagnosticEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $DiagnosticEventsTable> {
  $$DiagnosticEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get message => $composableBuilder(
    column: $table.message,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get detail => $composableBuilder(
    column: $table.detail,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DiagnosticEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DiagnosticEventsTable> {
  $$DiagnosticEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get message =>
      $composableBuilder(column: $table.message, builder: (column) => column);

  GeneratedColumn<String> get detail =>
      $composableBuilder(column: $table.detail, builder: (column) => column);

  GeneratedColumn<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => column,
  );
}

class $$DiagnosticEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DiagnosticEventsTable,
          DiagnosticEvent,
          $$DiagnosticEventsTableFilterComposer,
          $$DiagnosticEventsTableOrderingComposer,
          $$DiagnosticEventsTableAnnotationComposer,
          $$DiagnosticEventsTableCreateCompanionBuilder,
          $$DiagnosticEventsTableUpdateCompanionBuilder,
          (
            DiagnosticEvent,
            BaseReferences<
              _$AppDatabase,
              $DiagnosticEventsTable,
              DiagnosticEvent
            >,
          ),
          DiagnosticEvent,
          PrefetchHooks Function()
        > {
  $$DiagnosticEventsTableTableManager(
    _$AppDatabase db,
    $DiagnosticEventsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DiagnosticEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DiagnosticEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DiagnosticEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> message = const Value.absent(),
                Value<String?> detail = const Value.absent(),
                Value<int> timestampMs = const Value.absent(),
              }) => DiagnosticEventsCompanion(
                id: id,
                category: category,
                message: message,
                detail: detail,
                timestampMs: timestampMs,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String category,
                required String message,
                Value<String?> detail = const Value.absent(),
                required int timestampMs,
              }) => DiagnosticEventsCompanion.insert(
                id: id,
                category: category,
                message: message,
                detail: detail,
                timestampMs: timestampMs,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DiagnosticEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DiagnosticEventsTable,
      DiagnosticEvent,
      $$DiagnosticEventsTableFilterComposer,
      $$DiagnosticEventsTableOrderingComposer,
      $$DiagnosticEventsTableAnnotationComposer,
      $$DiagnosticEventsTableCreateCompanionBuilder,
      $$DiagnosticEventsTableUpdateCompanionBuilder,
      (
        DiagnosticEvent,
        BaseReferences<_$AppDatabase, $DiagnosticEventsTable, DiagnosticEvent>,
      ),
      DiagnosticEvent,
      PrefetchHooks Function()
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          AppSetting,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSetting,
            BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
          ),
          AppSetting,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      AppSetting,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSetting,
        BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
      ),
      AppSetting,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$NotesTableTableManager get notes =>
      $$NotesTableTableManager(_db, _db.notes);
  $$SyncOpsTableTableManager get syncOps =>
      $$SyncOpsTableTableManager(_db, _db.syncOps);
  $$PeersTableTableManager get peers =>
      $$PeersTableTableManager(_db, _db.peers);
  $$FileTransfersTableTableManager get fileTransfers =>
      $$FileTransfersTableTableManager(_db, _db.fileTransfers);
  $$RejectedAttemptsTableTableManager get rejectedAttempts =>
      $$RejectedAttemptsTableTableManager(_db, _db.rejectedAttempts);
  $$DiagnosticEventsTableTableManager get diagnosticEvents =>
      $$DiagnosticEventsTableTableManager(_db, _db.diagnosticEvents);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
}
