import 'package:dio/dio.dart';

import '../../../../core/domain/entities/zentao_ticket_form.dart';

/// The body of a classic ZenTao form with [files] picked in it: multipart, as
/// the web sends it, or just [fields] when there are none.
Object zentaoFormData(Map<String, Object> fields, List<DraftFile> files) =>
    files.isEmpty
    ? fields
    : FormData.fromMap({
        ...fields,
        'files[]': [
          for (final f in files)
            MultipartFile.fromBytes(f.bytes, filename: f.name),
        ],
        'labels[]': [for (final f in files) f.name],
      });
