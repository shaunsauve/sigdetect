import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

void main() {
  generateWav('assets/tones/discovery.wav', 800, 1200, 0.3); // Ascending
  generateWav('assets/tones/loss.wav', 1200, 800, 0.3);     // Descending
  generateWav('assets/tones/pulse.wav', 1000, 1000, 0.1);  // Short beep (100ms)
}

void generateWav(String path, double startFreq, double endFreq, double duration) {
  const int sampleRate = 44100;
  int numSamples = (sampleRate * duration).toInt();
  var samples = Int16List(numSamples);

  for (int i = 0; i < numSamples; i++) {
    double t = i / sampleRate;
    double progress = i / numSamples;
    double freq = startFreq + (endFreq - startFreq) * progress;
    double envelope = 1.0;
    if (progress < 0.1) envelope = progress / 0.1;
    if (progress > 0.9) envelope = (1.0 - progress) / 0.1;
    
    samples[i] = (sin(2 * pi * freq * t) * 32767 * 0.5 * envelope).toInt();
  }

  var file = File(path);
  file.createSync(recursive: true);
  var sink = file.openWrite();

  // WAV Header
  sink.add(Uint8List.fromList('RIFF'.codeUnits));
  var fileSize = 36 + numSamples * 2;
  var b = ByteData(4);
  
  b.setUint32(0, fileSize, Endian.little);
  sink.add(b.buffer.asUint8List());
  
  sink.add(Uint8List.fromList('WAVE'.codeUnits));
  sink.add(Uint8List.fromList('fmt '.codeUnits));
  
  b.setUint32(0, 16, Endian.little);
  sink.add(b.buffer.asUint8List());
  
  var b2 = ByteData(2);
  b2.setUint16(0, 1, Endian.little);
  sink.add(b2.buffer.asUint8List()); // PCM
  sink.add(b2.buffer.asUint8List()); // 1 channel
  
  b.setUint32(0, sampleRate, Endian.little);
  sink.add(b.buffer.asUint8List());
  
  b.setUint32(0, sampleRate * 2, Endian.little);
  sink.add(b.buffer.asUint8List());
  
  b2.setUint16(0, 2, Endian.little);
  sink.add(b2.buffer.asUint8List()); // BlockAlign
  
  b2.setUint16(0, 16, Endian.little);
  sink.add(b2.buffer.asUint8List()); // BitsPerSample
  
  sink.add(Uint8List.fromList('data'.codeUnits));
  
  b.setUint32(0, numSamples * 2, Endian.little);
  sink.add(b.buffer.asUint8List());
  
  sink.add(samples.buffer.asUint8List());
  sink.close();
  print('Generated $path');
}