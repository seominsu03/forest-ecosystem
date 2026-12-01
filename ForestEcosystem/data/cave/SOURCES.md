# 동굴 이미지 설치

외부: [Tofu Fields of Adventure](https://tofupixel.itch.io/fields-of-adventure)의 tileset.png를 exterior.png로 복사한다. 제한 라이선스이므로 원본·가공본 에셋을 공개 Git에 올리지 않는다.

내부: [Kenney Roguelike Caves & Dungeons](https://kenney.nl/assets/roguelike-caves-dungeons)의 Spritesheet/roguelikeDungeon_transparent.png를 interior.png로 복사한다. CC0. 동봉 KENNEY_LICENSE.txt를 참조한다.

두 PNG는 Git에서 제외한다. 없으면 화면은 도형으로 대체한다. 코드에서 외부 입구와 내부 벽·바닥 영역을 추출한다. 현재 이미지 추출·배치는 실행 확인 전이다.

2026-12-01 변경: 외부 입구는 사용자 요청에 따라 절벽형 Processing 도형으로 교체했다. exterior.png는 현재 표시하지 않으며 로컬 참고 자료로만 보관한다. 내부 타일 사용은 유지한다.
