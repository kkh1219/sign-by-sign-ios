# Sign by Sign iOS 앱

기존 `design.html` 화면을 Capacitor iOS 앱으로 묶고, 사용자가 본 간판을 직접 카드로 저장하는 기능을 추가했다. 기본 학습 카드는 여행 우선순위에 따라 21장이다. 기존 20장에는 Typecast 은경 MP3가 포함되고, 새 금연구역 카드는 기기 한국어 음성 합성을 사용한다.

## 사용 흐름

1. `Capture`에서 간판을 촬영한다. 앱은 카메라 권한을 이때 요청한다.
2. 기기 내 ML Kit 한국어 OCR이 사진의 한국어 줄을 추출한다. 여러 줄이면 사용자가 목표 표현을 고른다.
3. 한국어 텍스트를 수정하고 `Suggest English meaning`을 누르면 기기 내 한영 번역이 뜻을 제안한다. 첫 사용에는 언어 모델을 내려받느라 시간이 걸릴 수 있다. 번역 결과가 없거나 틀렸으면 직접 입력한다. 카테고리는 사용자가 선택한다.
4. 장소와 메모를 선택적으로 입력해 저장한다. 사진은 앱의 내부 저장소에, 카드 정보는 이 기기의 앱 저장소에 보관된다.
5. `My signs`에서 카드를 열람·삭제하거나 `Practice my signs`로 개인 카드만 스와이프 학습한다. 기본 카드와 합친 전체 학습에도 나타난다.

브라우저에서는 사진을 선택하면 AI가 사진 속 주요 한국어 간판과 영어 뜻, 카테고리, 맥락 설명을 제안한다. 결과를 확인·수정한 뒤 개인 카드로 저장한다. 이 웹 분석은 OpenAI API를 호출하므로 아래 로컬 서버와 별도 OpenAI API 키가 필요하다. iOS 앱은 기기 내 OCR과 번역 흐름을 사용한다. 개인 카드 발음은 기기 한국어 음성 합성을 사용하며, 기본 카드의 은경 MP3와 다르다.

## 웹에서 AI 간판 분석 실행

1. `.env.example`을 `.env`로 복사하고 `OPENAI_API_KEY`에 본인의 OpenAI API 키를 넣는다. 키는 채팅이나 `design.html`에 넣지 않는다. `.env`는 Git에서 제외된다.
2. `npm run dev:web`을 실행한다.
3. `http://127.0.0.1:8765/design.html`을 열고 `Capture`에서 사진을 선택한다. 서버가 AI에 이미지를 보내고, 한국어·영어 뜻·간단한 맥락을 반환한다. 읽지 못했거나 불확실하면 그 상태를 알려주며, 재분석하거나 직접 고칠 수 있다.

`file://`로 직접 여는 HTML에서는 보안을 위해 AI API 키를 사용할 수 없다. 사진을 AI로 분석하려면 위 로컬 서버 주소로 연다. 사용자가 저장한 카드·학습 기록은 해당 브라우저의 로컬 저장소에 남는다. 브라우저에서 선택한 사진은 분석 시 OpenAI로 전송된다.

## 빌드 및 실행

Xcode, iOS 플랫폼 또는 시뮬레이터 런타임, CocoaPods가 설치된 Mac이 필요하다. 최소 iOS 버전은 15.5다.

```sh
npm ci
npm run sync:ios
npm run open:ios
```

Xcode에서 `App` 스킴의 서명 팀을 선택하고 iPhone 또는 설치된 시뮬레이터로 실행한다. `design.html` 또는 `assets`를 수정한 뒤에는 `npm run sync:ios`를 다시 실행한다. 이 컴퓨터에서는 Xcode 16.2와 CocoaPods로 `cap sync ios`까지 확인했지만 iOS 실행 대상이 설치되지 않아 네이티브 빌드·실기기 OCR 검증은 아직 수행하지 못했다.

## 구현·데이터 결정

- 카메라: Capacitor Camera. 촬영한 사진을 앱 내부 `Directory.Data/captures`에 보관한다.
- 한국어 OCR: ML Kit Text Recognition v2, Korean 스크립트. 인터넷 없이 인식할 수 있다.
- 번역: ML Kit 온디바이스 한영 번역. 처음 사용할 때 언어 모델 다운로드가 필요할 수 있고, 실패해도 수동 입력할 수 있다.
- 카드: 한국어 표현과 영어 뜻은 저장 필수다. OCR·번역 결과를 그대로 정답으로 확정하지 않도록 편집 단계를 둔다.
- 개인 카드 삭제: 카드, 복습 기록, 앱 내부 사진을 삭제한다. 학습 기록 초기화는 개인 카드 자체를 유지한다.
- 이 버전에는 계정 동기화, 다른 기기로의 이전, 백업이 없다. 앱 삭제 시 개인 사진과 카드가 사라질 수 있다.

참고: [Capacitor iOS 설정](https://capacitorjs.com/docs/getting-started), [ML Kit 한국어 OCR 플러그인](https://github.com/capawesome-team/capacitor-mlkit/blob/main/packages/text-recognition/README.md), [ML Kit 번역 플러그인](https://github.com/capawesome-team/capacitor-mlkit/blob/main/packages/translation/README.md).
