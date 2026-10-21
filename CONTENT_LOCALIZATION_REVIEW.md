# Phase 23 콘텐츠·현지화 검수 기록

기준: `native/SignBySignCore/Sources/SignBySignContent/Resources/cards.json`, `en.json`, `ja.json`, `signs/` 사진 21장과 iPhone 화면 문구. 영어·일본어 설명은 각 간판의 한국어 원문과 사진 속 사용 상황을 기준으로 검토했다. 아래의 `내부 검수`는 자동 검사와 개발자 대조를 뜻하며 원어민 승인이 아니다.

| ID | 한국어 원문 | 사진 맥락 | 영어 의미 | 일본어 의미 | 내부 검수 |
| --- | --- | --- | --- | --- | --- |
| exit | 출구 | 지하철 통로 출구 방향 | Exit | 出口 | 통과 |
| takeout | 포장 가능 | 카페 입구의 포장 안내 | Takeaway available | 持ち帰りできます | 일본어 행동 설명 조정 |
| pharmacy | 약국 | 거리 약국 외벽 | Pharmacy | 薬局 | 통과 |
| noentry | 출입 금지 | 한옥 대문의 출입 제한 | No entry | 立入禁止 | 통과 |
| sale | 할인 | 상점의 할인 배너 | Sale / discount | 割引 | 통과 |
| checkin | 체크인 | 숙소 도착 장면 | Check-in | チェックイン | 사진 속 한국어 글자가 읽히지 않아 자산 교체 후보 |
| transfer | 환승 | 지하철 환승 방향 | Transfer | 乗り換え | 통과 |
| open | 영업중 | 영업 중인 식당 문 | Open for business | 営業中 | 영어의 문 개방 중의성 제거 |
| restroom | 화장실 | 시장의 화장실 방향 | Restroom | トイレ | 통과 |
| nosmoking | 금연구역 | 공원의 금연 표시 | No-smoking area | 禁煙エリア | 통과 |
| slippery | 미끄럼 주의 | 젖은 돌계단 경고 | Caution: slippery | 滑りやすいので注意 | 통과 |
| checkout | 계산대 | 시장 상점 계산대 | Checkout counter | レジ | 통과 |
| frontdesk | 프런트 | 숙소 접수대 | Front desk | フロント | 통과 |
| moneyexchange | 환전 | 환전소 정면 | Currency exchange | 両替 | 통과 |
| hanbokrental | 한복 대여 | 한복 대여점 | Hanbok rental | 韓服レンタル | 통과 |
| ticket | 매표소 | 궁궐 매표소 | Ticket office | チケット売り場 | 통과 |
| traditionaltea | 전통차 | 전통차 상점 | Traditional tea | 伝統茶 | 통과 |
| noodles | 칼국수 | 시장 칼국수 가게 | Knife-cut noodles | カルグクス | 통과 |
| fishmarket | 어시장 | 해산물 시장 | Fish market | 魚市場 | 통과 |
| beach | 해수욕장 | 해변 방향 표지 | Swimming beach | 海水浴場 | 영어·일본어 방향 설명 조정 |
| busstop | 버스 정류장 | 해안가 버스 정류장 | Bus stop | バス停 | 통과 |

## 화면 문구와 테스트

- en/ja UI 카탈로그 전체 키에 값이 있고 자리표시자 형식이 일치하는지 자동 검사한다. SwiftUI 화면의 정적 현지화 키 참조도 카탈로그와 대조한다.
- 기본 21장 × 2언어의 뜻풀이와 장소를 네트워크 없이 `LoadExplanation`으로 열어 본다.
- 0·1·21장 숫자 표현 중 영어 단수형이 필요한 장수 선택, 복습, 완료, 개인 카드 문구를 별도 번역 키로 처리한다. 학습 진행 수는 언어별 순서와 접근성 문구를 사용한다.
- 일본어 화면에서 학습 카드의 장소와 범주를 별도 행에 두어 긴 지명·범주명이 한 줄에서 서로 잘리지 않게 한다.
- 한국어 원문을 보여 주는 주요 화면은 글꼴을 유지하면서 VoiceOver 표현 요소에 `ko-KR` 읽기 언어를 지정한다. 실제 발화와 요소 순서는 Phase 24의 실기기 VoiceOver 검증 대상이다.

## 출시 게이트

영어·일본어 원어민의 독립 검수 **미승인**. 원어민 검수자는 각 언어 파일의 21장 뜻·현장 설명, 지명 표기, UI 오류·접근성 문구를 사진과 함께 확인하고 승인자·일자를 기록해야 한다. 생성 사진의 장소 표시는 실측 위치 정보가 아니므로 실제 장소로 오인되지 않는지도 확인해야 한다. `checkin` 사진의 한국어 간판 가독성은 자산 교체 또는 명시적 승인 대상으로 남긴다.
