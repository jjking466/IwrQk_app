import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:iwrqk/i18n/strings.g.dart';

import '../../../components/dialogs/loading_dialog/widget.dart';
import '../../../const/widget.dart';
import '../../../data/models/json_compat.dart';
import '../../../data/providers/api_provider.dart';
import '../../../utils/display_util.dart';

class RegisterController extends GetxController with StateMixin {
  final RegExp emailRegExp = RegExp(WidgetConst.emailRegExp);
  final _formKey = GlobalKey<FormState>();
  String? email;
  String? captcha;

  late String _captchaId;

  final Rx<Uint8List> _imageData = Rx<Uint8List>(Uint8List(0));

  Uint8List get imageData => _imageData.value;

  GlobalKey<FormState> get formKey => _formKey;

  @override
  void onInit() {
    super.onInit();
    loadData();
  }

  Future<void> loadData() async {
    change(null, status: RxStatus.loading());
    try {
      await ApiProvider.networkProvider.get("/captcha").then((value) {
        final data = jMap(value.data);
        final inner = jMap(data["data"]);
        final image = jStr(data["data"] is String ? data["data"] : inner["data"]);
        _imageData.value = base64Decode(image.split(',').last);
        _captchaId = jStr(data["id"] ?? inner["id"]);
      });
      change(null, status: RxStatus.success());
    } catch (e) {
      change(null, status: RxStatus.error(e.toString()));
    }
  }

  void register() {
    if (!formKey.currentState!.validate()) return;
    formKey.currentState!.save();
    Get.dialog(
      LoadingDialog(
        task: () async {
          await ApiProvider.register(_captchaId, email!, captcha!)
              .then((value) {
            if (!value.success) {
              throw DisplayUtil.getErrorMessage(value.message!);
            }
          });
        },
        onFail: () {
          loadData();
        },
        successMessage: t.message.account.register_success,
        onSuccess: () {
          Get.back();
        },
      ),
      barrierDismissible: false,
    );
  }
}
