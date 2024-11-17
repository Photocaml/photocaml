import mediapipe as mp
from mediapipe.tasks import python
from mediapipe.tasks.python import vision

model_path = "models/efficientdet_lite0.tflite"

BaseOptions = mp.tasks.BaseOptions
ObjectDetector = mp.tasks.vision.ObjectDetector
ObjectDetectorOptions = mp.tasks.vision.ObjectDetectorOptions
VisionRunningMode = mp.tasks.vision.RunningMode

options = ObjectDetectorOptions(
    base_options=BaseOptions(model_asset_path=model_path),
    score_threshold=0.3,
    running_mode=VisionRunningMode.IMAGE,
)


with ObjectDetector.create_from_options(options) as detector:
    mp_image = mp.Image.create_from_file("DSC_0914.JPG")
    detection_result = detector.detect(mp_image)
    print(detection_result)

ImageClassifier = mp.tasks.vision.ImageClassifier
ImageClassifierOptions = mp.tasks.vision.ImageClassifierOptions

model_path = "models/efficientnet_lite0.tflite"
options = ImageClassifierOptions(
    base_options=BaseOptions(model_asset_path=model_path),
    score_threshold=0.3,
    running_mode=VisionRunningMode.IMAGE,
)

with ImageClassifier.create_from_options(options) as classifier:
    mp_image = mp.Image.create_from_file("DSC_0914.JPG")
    detection_result = classifier.classify(mp_image)
    print(detection_result)
