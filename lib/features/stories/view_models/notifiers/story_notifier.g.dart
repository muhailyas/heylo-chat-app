// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'story_notifier.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(StoryNotifier)
const storyProvider = StoryNotifierProvider._();

final class StoryNotifierProvider
    extends $AsyncNotifierProvider<StoryNotifier, List<List<StoryModel>>> {
  const StoryNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'storyProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$storyNotifierHash();

  @$internal
  @override
  StoryNotifier create() => StoryNotifier();
}

String _$storyNotifierHash() => r'153e373851a5fa00098fad506e1f517b1978132c';

abstract class _$StoryNotifier extends $AsyncNotifier<List<List<StoryModel>>> {
  FutureOr<List<List<StoryModel>>> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final created = build();
    final ref =
        this.ref
            as $Ref<AsyncValue<List<List<StoryModel>>>, List<List<StoryModel>>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<
                AsyncValue<List<List<StoryModel>>>,
                List<List<StoryModel>>
              >,
              AsyncValue<List<List<StoryModel>>>,
              Object?,
              Object?
            >;
    element.handleValue(ref, created);
  }
}
