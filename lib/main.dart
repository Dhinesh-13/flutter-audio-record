import 'dart:io';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Voice Recorder',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: VoiceRecorderScreen(),
    );
  }
}

class AudioRecording {
  final String id;
  final String filePath;
  final String displayName;
  final DateTime createdAt;

  AudioRecording({
    required this.id,
    required this.filePath,
    required this.displayName,
    required this.createdAt,
  });
}

class VoiceRecorderScreen extends StatefulWidget {
  @override
  _VoiceRecorderScreenState createState() => _VoiceRecorderScreenState();
}

class _VoiceRecorderScreenState extends State<VoiceRecorderScreen> {
  // Recording related
  final AudioRecorder _recorder = AudioRecorder();
  bool _isRecording = false;
  String _currentRecordingPath = '';
  
  // Audio playback related
  final AudioPlayer _audioPlayer = AudioPlayer();
  String? _currentlyPlayingId;
  
  // Recordings list
  List<AudioRecording> _recordings = [];
  
  // Timer for recording duration
  int _recordingDuration = 0;
  late Stream<int> _timerStream;

  @override
  void initState() {
    super.initState();
    _requestPermissions();
  }

  @override
  void dispose() {
    _recorder.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _requestPermissions() async {
    await [
      Permission.microphone,
      Permission.storage,
    ].request();
  }

  Future<String> _getRecordingPath() async {
    final directory = await getApplicationDocumentsDirectory();
    final fileName = 'recording_${DateTime.now().millisecondsSinceEpoch}.wav';
    return '${directory.path}/$fileName';
  }

  // Start Recording
  Future<void> _startRecording() async {
    try {
      if (await _recorder.hasPermission()) {
        final path = await _getRecordingPath();
        
        await _recorder.start(
          const RecordConfig(
            encoder: AudioEncoder.wav,
            bitRate: 128000,
            sampleRate: 44100,
          ),
          path: path,
        );

        setState(() {
          _isRecording = true;
          _currentRecordingPath = path;
          _recordingDuration = 0;
        });

        // Start timer
        _timerStream = Stream.periodic(const Duration(seconds: 1), (i) => i + 1);
        _timerStream.listen((duration) {
          if (_isRecording) {
            setState(() {
              _recordingDuration = duration;
            });
          }
        });
      }
    } catch (e) {
      print('Error starting recording: $e');
    }
  }

  // Stop Recording
  Future<void> _stopRecording() async {
    try {
      final path = await _recorder.stop();

      if (path != null) {
        final recording = AudioRecording(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          filePath: path,
          displayName: 'Recording ${_recordings.length + 1}',
          createdAt: DateTime.now(),
        );

        setState(() {
          _recordings.insert(0, recording);
          _isRecording = false;
          _recordingDuration = 0;
        });
      }
    } catch (e) {
      print('Error stopping recording: $e');
    }
  }

  // Play Audio
  Future<void> _playAudio(AudioRecording recording) async {
    try {
      if (_currentlyPlayingId == recording.id) {
        await _audioPlayer.stop();
        setState(() {
          _currentlyPlayingId = null;
        });
      } else {
        await _audioPlayer.stop();
        await _audioPlayer.play(DeviceFileSource(recording.filePath));
        setState(() {
          _currentlyPlayingId = recording.id;
        });

        _audioPlayer.onPlayerComplete.listen((_) {
          setState(() {
            _currentlyPlayingId = null;
          });
        });
      }
    } catch (e) {
      print('Error playing audio: $e');
    }
  }

  // Delete Recording
  Future<void> _deleteRecording(AudioRecording recording) async {
    try {
      final file = File(recording.filePath);
      if (await file.exists()) {
        await file.delete();
      }
      
      setState(() {
        _recordings.removeWhere((r) => r.id == recording.id);
        if (_currentlyPlayingId == recording.id) {
          _currentlyPlayingId = null;
          _audioPlayer.stop();
        }
      });
    } catch (e) {
      print('Error deleting recording: $e');
    }
  }

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Voice Recorder'),
        backgroundColor: Colors.blue,
      ),
      body: Column(
        children: [
          // Recording Controls Section
          Container(
            padding: const EdgeInsets.all(20),
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[300]!),
            ),
            child: Column(
              children: [
                // Recording Button and Timer
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: _isRecording ? _stopRecording : _startRecording,
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _isRecording ? Colors.red : Colors.blue,
                          boxShadow: [
                            BoxShadow(
                              color: (_isRecording ? Colors.red : Colors.blue)
                                  .withOpacity(0.3),
                              spreadRadius: _isRecording ? 8 : 4,
                              blurRadius: 10,
                            ),
                          ],
                        ),
                        child: Icon(
                          _isRecording ? Icons.stop : Icons.mic,
                          color: Colors.white,
                          size: 40,
                        ),
                      ),
                    ),
                    if (_isRecording) ...[
                      const SizedBox(width: 20),
                      Column(
                        children: [
                          Text(
                            'Recording...',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: Colors.red,
                            ),
                          ),
                          Text(
                            _formatDuration(_recordingDuration),
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.red,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          // Recordings List Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(Icons.list, color: Colors.grey[600]),
                const SizedBox(width: 8),
                Text(
                  'Recordings (${_recordings.length})',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[700],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Recordings List
          Expanded(
            child: _recordings.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.mic_none,
                          size: 64,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No recordings yet',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Tap the microphone to start recording',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: _recordings.length,
                    itemBuilder: (context, index) {
                      final recording = _recordings[index];
                      final isPlaying = _currentlyPlayingId == recording.id;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        elevation: 2,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isPlaying 
                                ? Colors.green 
                                : Colors.blue,
                            child: Icon(
                              isPlaying ? Icons.pause : Icons.play_arrow,
                              color: Colors.white,
                            ),
                          ),
                          title: Text(
                            recording.displayName,
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                          subtitle: Text(
                            '${recording.createdAt.day}/${recording.createdAt.month}/${recording.createdAt.year} ${recording.createdAt.hour}:${recording.createdAt.minute.toString().padLeft(2, '0')}',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: Icon(
                                  isPlaying ? Icons.pause_circle : Icons.play_circle,
                                  color: isPlaying ? Colors.green : Colors.blue,
                                  size: 32,
                                ),
                                onPressed: () => _playAudio(recording),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete,
                                  color: Colors.red,
                                ),
                                onPressed: () => _showDeleteDialog(recording),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(AudioRecording recording) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Recording'),
          content: Text('Are you sure you want to delete "${recording.displayName}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                _deleteRecording(recording);
              },
              child: const Text('Delete', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }
}
