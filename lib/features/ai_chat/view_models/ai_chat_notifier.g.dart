// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'ai_chat_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(AiChatNotifier)
const aiChatProvider = AiChatNotifierFamily._();

final class AiChatNotifierProvider
    extends $NotifierProvider<AiChatNotifier, ChatRoomState> {
  const AiChatNotifierProvider._({
    required AiChatNotifierFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'aiChatProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$aiChatNotifierHash();

  @override
  String toString() {
    return r'aiChatProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  AiChatNotifier create() => AiChatNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ChatRoomState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ChatRoomState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AiChatNotifierProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$aiChatNotifierHash() => r'933da1b7667110c581b10187c62ac76426af0d81';

final class AiChatNotifierFamily extends $Family
    with
        $ClassFamilyOverride<
          AiChatNotifier,
          ChatRoomState,
          ChatRoomState,
          ChatRoomState,
          String
        > {
  const AiChatNotifierFamily._()
    : super(
        retry: null,
        name: r'aiChatProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  AiChatNotifierProvider call(String roomId) =>
      AiChatNotifierProvider._(argument: roomId, from: this);

  @override
  String toString() => r'aiChatProvider';
}

abstract class _$AiChatNotifier extends $Notifier<ChatRoomState> {
  late final _$args = ref.$arg as String;
  String get roomId => _$args;

  ChatRoomState build(String roomId);
  @$mustCallSuper
  @override
  void runBuild() {
    final created = build(_$args);
    final ref = this.ref as $Ref<ChatRoomState, ChatRoomState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ChatRoomState, ChatRoomState>,
              ChatRoomState,
              Object?,
              Object?
            >;
    element.handleValue(ref, created);
  }
}
