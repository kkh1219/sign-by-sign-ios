# Sign by Sign 디자인 조사와 적용 기록

조사일: 2026-10-20. 대상은 한글을 대략 읽을 수 있고 한국 방문 전후에 실제 간판의 뜻을 익히려는 사용자다. Mobbin의 공개 교육 앱 화면을 참고했으며, 순위나 사용성 실험 결과가 공개된 자료는 확인되지 않았다. 따라서 아래 선택은 검증된 단일 “최고 디자인”이라는 주장 대신, 공개 사례와 플랫폼 지침에 맞춘 설계 판단이다.

## 살펴본 화면

| 공개 사례 | 관찰한 요소 | 이 앱에 적용한 부분 |
|---|---|---|
| [Brilliant — Practice Session](https://mobbin.com/explore/screens/05b3f5f2-735b-4e16-b052-3c2cd900d975) | 짧은 연습 제안을 홈의 우선 행동으로 제시하고, 이어 하기 경로를 별도로 둔다. | 홈의 첫 화면에 Quick practice 영역과 고정 시작 버튼을 두고, 진행 중 세션은 Continue로 다시 연다. |
| [Babbel — Progress Screen](https://mobbin.com/explore/screens/2f1af114-b64e-40b9-9434-97d7114bd4fc) | 완료 정도를 한눈에 보여주고, 복습 행동을 바로 연결한다. | 본 간판 수와 진행 막대를 간결하게 표시하고, 저장한 간판이 있으면 홈과 세션 요약에서 복습으로 이어 준다. |
| [Babbel — Review Dashboard](https://mobbin.com/explore/screens/acf4f27b-af64-4076-b5b9-d763f3449846) | 복습 시점과 Review now 버튼이 눈에 잘 띄도록 배치된다. | 복습 카드가 있을 때 홈에 복습 진입점을 표시하고, 요약 화면에서는 복습 버튼을 기본 행동으로 둔다. |
| [Mobbin 교육 앱 모음](https://mobbin.com/explore/mobile/app-categories/education) | 학습 앱 전반에 진행 표시, 카드, 범주 선택, 하단 탐색이 반복된다. | 세션 중에는 진행 표시와 간판 사진에 집중하고, 홈에서 범주 칩과 하단 탭을 제공한다. |

Mobbin 사례는 화면 구조와 시각적 우선순위의 참고 자료로 사용했다. 간판 사진, 카피, 색상과 컴포넌트는 이 프로토타입의 목적에 맞게 별도로 설계했다.

## 인터랙션 판단

- [Apple Gestures](https://developer.apple.com/design/human-interface-guidelines/gestures/): 사용자 제스처는 발견 가능해야 하고, 움직이는 동안 결과를 예측할 수 있는 반응이 필요하며, 핵심 행동의 유일한 경로여서는 안 된다. 카드 좌우 이동에 따라 방향 배지, 카드 아래 색, 대응 버튼을 함께 강조하고 동일한 두 버튼을 항상 노출했다.
- [Apple Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility/): 스와이프와 동일한 버튼 경로를 제공하고 충분한 터치 크기와 간격을 확보했다. 선택 버튼은 62px 높이이며, 키보드 좌우 화살표를 지원하고 화면 전환 후 제목으로 초점을 옮긴다.
- [Apple Motion](https://developer.apple.com/design/human-interface-guidelines/motion/): 움직임은 선택 방향을 알려주는 짧은 카드 이동에 제한하고 reduced motion 설정에서 애니메이션을 최소화했다.
- [Apple Feedback](https://developer.apple.com/design/human-interface-guidelines/feedback): 색만으로 상태를 알리지 않도록 텍스트 배지와 선택 결과 문구를 함께 보여 준다. 뜻풀이 화면의 진행 막대는 응답이 저장된 뒤에 증가한다.

## 구현 확인 항목

1. 왼쪽 드래그 또는 I don't know는 복습 대상으로 저장하고 뜻풀이를 연다.
2. 오른쪽 드래그 또는 I know는 복습 대상에서 제외하고 뜻풀이를 연다.
3. 짧거나 수직인 드래그는 응답으로 처리하지 않는다.
4. 뜻풀이의 Change choice는 최종 분류와 복습 목록을 갱신한다.
5. 세션 종료 시 저장한 간판이 있으면 요약의 기본 버튼이 복습으로 이동한다.

공개 Mobbin 화면은 일부만 볼 수 있어 실제 사용 지표, A/B 실험, 비공개 상세 플로우까지 검증한 것은 아니다. 후속 실사용 테스트에서는 좌우 의미 이해, 오분류율, 간판 문구 가독성, 짧은 화면에서 버튼 접근성을 확인하는 것이 좋다.
