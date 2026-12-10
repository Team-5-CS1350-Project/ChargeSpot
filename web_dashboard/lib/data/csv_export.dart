import 'csv_export_stub.dart' if (dart.library.js_interop) 'csv_export_web.dart' as impl;

/// Triggers a browser download on Web; returns false on non-web platforms [RPT-4].
bool downloadCsvFile(String filename, String csv) => impl.downloadCsvFile(filename, csv);
