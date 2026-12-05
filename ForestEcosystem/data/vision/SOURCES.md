# 손 인식 모델·런타임 출처

- Palm Detection: https://github.com/opencv/opencv_zoo/tree/main/models/palm_detection_mediapipe
- Hand Pose: https://github.com/opencv/opencv_zoo/tree/main/models/handpose_estimation_mediapipe
- ONNX 모델은 수정하지 않았습니다. 각 디렉터리의 Apache 2.0 LICENSE를 이 폴더에 보존했습니다.
- 모델 전처리·좌표 복원은 OpenCV Zoo를 참고하여 Java로 작성했습니다. 단일 손 판정과 엄지 방향 분류는 프로젝트 규칙입니다.
- ONNX Runtime Java 1.20.0 (Microsoft, MIT): https://onnxruntime.ai/docs/get-started/with-java.html
- 배포 원본: https://repo.maven.apache.org/maven2/com/microsoft/onnxruntime/onnxruntime/1.20.0/onnxruntime-1.20.0.jar
- 라이브러리 라이선스·고지는 원본 JAR 내부에 포함되어 있습니다. 원본 JAR을 수정 없이 code/에 복사했습니다.
- 카메라: Processing Video Library 2.2.2, https://github.com/processing/processing-video
- 기존 얼굴·웃음 XML과 OpenCV for Processing 의존성은 제거했습니다.
