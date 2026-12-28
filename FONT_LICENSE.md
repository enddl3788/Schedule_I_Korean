# 폰트 라이선스 고지

이 패치에 포함된 폰트 **S1KR Hangul** (`payload/S1KR_Hangul.ttf`)은
㈜우아한형제들의 **배달의민족 을지로체**를 바탕으로 만든 파생 폰트입니다.

- 원본 폰트: 배달의민족 을지로체 — Copyright © 2019, Woowa Brothers Corporation (http://www.woowahan.com)
- 공식 배포처: https://www.woowahan.com/fonts
- 라이선스: SIL Open Font License 1.1 — 전문은 `payload/S1KR_Hangul_OFL.txt` (원본 폰트에 들어 있던 내용)

## 원본과 다른 점

- 글자 모양과 폭은 원본과 같습니다.
- 폰트 안의 글자 번호(글리프 인덱스)만 뒤로 옮겼습니다. 게임에 미리 저장된 글자와 번호가 겹쳐
  `E`가 `C`로, `7`이 `5`로 보이던 문제를 막기 위해서입니다. (변환 스크립트: `src/font/make_font.py`)
- 라이선스의 이름 보호 조건(Reserved Font Name)에 따라 폰트 이름을 바꿨습니다.

파생 폰트에도 같은 SIL Open Font License 1.1이 적용되며, 폰트만 따로 판매할 수 없습니다.
이 파생 폰트는 ㈜우아한형제들이 만들거나 보증한 것이 아닙니다.

폰트 사용을 원치 않으면 설치 후 게임 폴더의 `BepInEx\Translation\ko\S1KR_Hangul.ttf`
(MelonLoader는 `AutoTranslator\Translation\ko\S1KR_Hangul.ttf`)를 지우면 됩니다. 다만 한글이 네모(ㅁ)로 보일 수 있습니다.
