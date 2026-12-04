import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class LocalPhoto extends StatelessWidget {
  final XFile file;
  final double width;
  final double height;
  final BoxFit fit;
  const LocalPhoto({super.key, required this.file, required this.width, required this.height, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: file.readAsBytes(),
        builder: (context, snapshot) => snapshot.hasData
            ? Image.memory(snapshot.data!, width: width, height: height, fit: fit)
            : SizedBox(width: width, height: height, child: const Center(child: Icon(Icons.image_outlined, color: Colors.black38))),
      );
}
