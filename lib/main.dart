import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audioplayers/audioplayers.dart';

void main() {
  runApp(YogaApp());
}

class YogaApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cat-Cow Flow',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.deepPurple),
      home: SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(seconds: 2), () {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PosePreviewScreen()));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.deepPurple,
      body: Center(
        child: Text(
          'Yoga Session\nCat-Cow Flow',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 28,
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

class PosePreviewScreen extends StatefulWidget {
  @override
  _PosePreviewScreenState createState() => _PosePreviewScreenState();
}

class _PosePreviewScreenState extends State<PosePreviewScreen> {
  Map<String, dynamic>? sessionData;
  List<Map<String, String>> previewSlides = [];

  @override
  void initState() {
    super.initState();
    loadSession();
  }

  Future<void> loadSession() async {
    final String response = await rootBundle.loadString('assets/CatCowJson.json');
    final data = json.decode(response);
    final sequence = data['sequence'] as List<dynamic>;
    final imageAssets = data['assets']['images'] as Map<String, dynamic>;

    for (var segment in sequence) {
      final scriptList = segment['script'] as List<dynamic>;
      for (var script in scriptList) {
        previewSlides.add({
          'text': script['text'],
          'image': 'assets/images/${imageAssets[script['imageRef']]}'
        });
      }
    }

    setState(() {
      sessionData = data;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (sessionData == null) {
      return Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Preview Poses'),
      ),
      body: ListView.builder(
        itemCount: previewSlides.length,
        itemBuilder: (context, index) {
          final slide = previewSlides[index];
          return Card(
            margin: EdgeInsets.all(10),
            child: Column(
              children: [
                Image.asset(slide['image']!),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Text(slide['text']!, style: TextStyle(fontSize: 18)),
                )
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.pushReplacement(
              context, MaterialPageRoute(builder: (_) => YogaPlayerScreen()));
        },
        label: Text("Start Session"),
        icon: Icon(Icons.play_arrow),
      ),
    );
  }
}

class YogaPlayerScreen extends StatefulWidget {
  @override
  _YogaPlayerScreenState createState() => _YogaPlayerScreenState();
}

class _YogaPlayerScreenState extends State<YogaPlayerScreen> {
  Map<String, dynamic>? sessionData;
  List<List<Map<String, dynamic>>> segments = [];
  List<List<int>> durations = [
    [13, 10, 9],
    [5, 6, 4],
    [2, 2, 10],
  ];

  int currentSegmentIndex = 0;
  int currentSlideIndex = 0;
  bool isPlaying = false;
  bool isSessionComplete = false;
  bool isPaused = false;
  AudioPlayer audioPlayer = AudioPlayer();
  AudioPlayer bgMusicPlayer = AudioPlayer();
  Timer? slideTimer;
  int remainingTime = 0;

  @override
  void initState() {
    super.initState();
    loadSession();
  }

  Future<void> loadSession() async {
    final String response = await rootBundle.loadString('assets/CatCowJson.json');
    final data = json.decode(response);
    sessionData = data;

    final sequence = data['sequence'] as List<dynamic>;
    for (var segment in sequence) {
      final scriptList = segment['script'] as List<dynamic>;
      final audioRef = segment['audioRef'];
      final scripts = scriptList.map((script) => {
            'text': script['text'],
            'imageRef': script['imageRef'],
            'audioRef': audioRef,
          }).toList();
      segments.add(scripts);
    }

    setState(() {});
    playSegment(0);

    // Play soft background music (looped)
    await bgMusicPlayer.setReleaseMode(ReleaseMode.loop);
    await bgMusicPlayer.play(AssetSource('audio/bg_music.mp3'));
  }

  void playSegment(int segmentIndex) async {
    if (segmentIndex >= segments.length) {
      setState(() {
        isPlaying = false;
        isSessionComplete = true;
      });
      return;
    }

    final audioRef = segments[segmentIndex][0]['audioRef'];
    final fileName = sessionData!['assets']['audio'][audioRef];

    currentSegmentIndex = segmentIndex;
    currentSlideIndex = 0;

    await audioPlayer.stop();
    await audioPlayer.play(AssetSource('audio/$fileName'));

    playSlide(0);
  }

  void playSlide(int slideIndex) {
    slideTimer?.cancel();

    if (slideIndex >= 3) {
      Future.delayed(Duration(milliseconds: 500), () {
        playSegment(currentSegmentIndex + 1);
      });
      return;
    }

    setState(() {
      currentSlideIndex = slideIndex;
      isPlaying = true;
      remainingTime = durations[currentSegmentIndex][slideIndex];
    });

    slideTimer = Timer.periodic(Duration(seconds: 1), (timer) {
      if (!isPaused) {
        setState(() {
          remainingTime--;
        });
        if (remainingTime <= 0) {
          timer.cancel();
          playSlide(slideIndex + 1);
        }
      }
    });
  }

  void togglePlayPause() async {
    if (isPaused) {
      setState(() {
        isPaused = false;
      });
      audioPlayer.resume();
      bgMusicPlayer.resume();
    } else {
      setState(() {
        isPaused = true;
      });
      audioPlayer.pause();
      bgMusicPlayer.pause();
    }
  }

  void restartSession() {
    setState(() {
      currentSegmentIndex = 0;
      currentSlideIndex = 0;
      isSessionComplete = false;
    });
    playSegment(0);
  }

  @override
  void dispose() {
    audioPlayer.dispose();
    bgMusicPlayer.dispose();
    slideTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (sessionData == null || segments.isEmpty) {
      return Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final slide = segments[currentSegmentIndex][currentSlideIndex];
    final imagePath = 'assets/images/${sessionData!['assets']['images'][slide['imageRef']]}';
    final totalSlides = segments.fold(0, (sum, s) => sum + s.length);
    final currentSlideNumber = currentSegmentIndex * 3 + currentSlideIndex + 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(sessionData!['metadata']['title']),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(
              "$currentSlideNumber / $totalSlides",
              style: TextStyle(fontSize: 18, color: Colors.grey[700]),
            ),
            SizedBox(height: 10),
            Text(
              "Time left: ${remainingTime}s",
              style: TextStyle(fontSize: 20, color: Colors.black),
            ),
            SizedBox(height: 10),
            Expanded(child: Image.asset(imagePath)),
            SizedBox(height: 20),
            Text(
              slide['text'],
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
              textAlign: TextAlign.center,
            ),
            Spacer(),
            if (!isSessionComplete) ...[
              ElevatedButton.icon(
                onPressed: togglePlayPause,
                icon: Icon(isPaused ? Icons.play_arrow : Icons.pause),
                label: Text(isPaused ? "Play" : "Pause"),
              ),
            ],
            if (isSessionComplete) ...[
              Text(
                "Session Complete 🎉",
                style: TextStyle(fontSize: 22, color: Colors.green),
              ),
              SizedBox(height: 10),
              ElevatedButton(
                onPressed: restartSession,
                child: Text("Restart Session"),
              )
            ],
            SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
