# 외부 동물 3D 모델

- 노루: Roe Deer Buck — vinish.dev, https://vinish.dev/free-3d-models/deer-elk-and-moose, CC BY 4.0. 압축 tevy 모델 대신 비압축 원본 사용.
- 고라니: White-Tailed Doe — vinish.dev, 같은 페이지, CC BY 4.0. 황갈색 털·꼬리·목·주둥이·송곳니 수정.
- 삵 대체: Bengal Cat — vinish.dev, https://vinish.dev/free-3d-models/cats, CC BY 4.0. 경량화 및 원본 동작 베이크.
- 담비 대체: Ferret — Poly by Google, https://poly.pizza/m/4I1SBFHWuSo, [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). 정적 메시 경량화 후 걷기·달리기·꼬리 움직임을 절차적으로 생성.

CC BY 4.0: https://creativecommons.org/licenses/by/4.0/
수정 공통: 좌표·크기 정규화, 메시 경량화, GLB 동작을 CPU 계산한 위치·법선 프레임으로 변환. 원본 이미지 텍스처 유지. 노루·고라니·삵은 원본 동작 데이터, 담비는 원본에 없던 단순화된 메시 변형 동작이다. 별도 GLB 로더나 런타임 라이브러리가 필요하지 않다.

원본 GLB는 로컬에 보존하고 실행에 필요한 변환 데이터·텍스처는 Git에 포함한다. 제작자·라이선스·수정 고지는 각 모델 폴더 NOTICE.md를 참조한다. 앱 실행·Processing 빌드·테스트 미수행.
