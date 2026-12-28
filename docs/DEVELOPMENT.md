# Development

These notes used to sit in the README.

## Create a new model with freezed and json_serializable

Create a Dart file for the model, for example `my_model.dart`:

```dart
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:json_annotation/json_annotation.dart';

part 'my_model.freezed.dart';
part 'my_model.g.dart';

@freezed
class MyModel with _$MyModel {
  @JsonSerializable(explicitToJson: true)
  factory MyModel({
    required String name,
    required int age,
  }) = _MyModel;

  factory MyModel.fromJson(Map<String, dynamic> json) =>
      _$MyModelFromJson(json);
}
```

Then:

```
dart run build_runner build
```

## Adding images with flutter_gen

Put files in `assets/png/` or `assets/svg/`, then:

```
flutter pub run flutter_gen
```

Generated files go to `lib/generated/`. Import `package:heyo/generated/assets.gen.dart`.

## Localisation

Edit JSON under `assets/locales/`, then run `flutter_gen` again. Use `LocaleKeys` from the generated assets file.
