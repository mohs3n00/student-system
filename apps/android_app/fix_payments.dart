
import 'dart:io';

void main() {
  final file = File('e:/Student System/apps/android_app/lib/features/teacher/screens/teacher_payments_screen.dart');
  var content = file.readAsStringSync();

  // Replace build method start to use Scaffold
  content = content.replaceFirst('    return Column(', '    return Scaffold(\n      backgroundColor: Colors.transparent,\n      body: Column(');
  
  // Find the end of the build method
  // We look for '        ],
  //     ),
  //   );
  // }
  // 
  //   Widget _buildScannerTab() {'
  final scannerTabIdx = content.indexOf('  Widget _buildScannerTab() {');
  final endBuildIdx = content.lastIndexOf('    );', scannerTabIdx);
  
  if (endBuildIdx != -1) {
    content = content.replaceRange(endBuildIdx, endBuildIdx + 6, '    ),\n    );');
  }
  
  file.writeAsStringSync(content);
}

