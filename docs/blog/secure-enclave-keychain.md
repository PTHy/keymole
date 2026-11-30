# Keymole에서 Secure Enclave와 Keychain이 API 키를 보호하는 방식

> 게시용 초안 · 저장소 비공개, 공개 준비 중

API 키를 AI 채팅에 붙여 넣지 않으려고 로컬 키체인에 저장했다면, 한 가지 질문이 남는다. 같은 Mac에서 명령을 실행하는 에이전트가 그 값을 다시 꺼낼 때 누가 승인하는가? Keymole에서는 **항목을 저장하는 순간의 ‘2차 승인’ 설정**이 답을 결정한다.

## 키체인 항목 하나에 무엇이 들어가나

`RefStore.create`는 generic password 항목을 만든다. 서비스 이름은 `keymole`, 계정 이름은 `km_`으로 시작하는 참조다. 이름표와 유효 기간, 보호 여부를 값과 별도로 기록한다. 그러므로 이름표에는 키 자체를 넣지 않는 편이 좋다. [RefStore.create와 list](../../Sources/KeymoleCore/RefStore.swift)

2차 승인을 끄고 저장하면 값 필드에는 API 키의 UTF-8 바이트가 들어간다. 이 항목은 키체인의 접근 제어로 보호되며 Keymole 자체의 추가 복호화 단계는 없다. 켜고 저장하면 앱은 `GuardedValue.seal`의 결과를 값 필드에 넣는다. Secure Enclave 키를 만들 수 없으면 저장은 오류로 끝난다. 나중에 설정을 바꿔도 기존 항목의 바이트는 바뀌지 않는다. [앱의 create(value:)](../../Sources/Keymole/KeymoleApp.swift) · [RefStore.create](../../Sources/KeymoleCore/RefStore.swift)

## 보호된 값을 저장하고 다시 여는 과정

1. 저장할 때 앱은 Secure Enclave P-256 키 쌍과 별도의 임시 P-256 키 쌍을 만든다. Enclave 개인 키의 접근 제어에는 `.privateKeyUsage`와 `.userPresence`를 지정한다.
2. 임시 개인 키와 Enclave 공개 키로 공유 비밀을 계산한 뒤, HKDF-SHA256으로 32바이트 대칭 키를 파생한다. 앱이 이 키로 API 키 원문을 AES-GCM 암호화한다.
3. 키체인 값에는 형식 표식, Enclave 키를 다시 여는 데 쓰는 데이터 표현과 그 길이, 임시 공개 키, AES-GCM 암호문 묶음이 들어간다. API 키 원문을 Secure Enclave 내부에 보관하는 구조로 오해하기 쉬운데, Enclave가 담당하는 것은 복호화에 필요한 개인 키 연산이다. [GuardedValue.seal과 symmetricKey](../../Sources/KeymoleCore/GuardedValue.swift)

`run`이나 `apply`가 보호된 항목을 만나면 CLI는 작업과 시크릿 이름을 표시하며 기기 소유자 인증을 요청한다. 인증이 거부되면 대상 명령 실행이나 파일 대치 전에 중단한다. 성공하면 `GuardedValue.open`은 그 인증 컨텍스트로 Enclave 키를 다시 열고, 임시 공개 키와의 연산으로 같은 공유 비밀을 구한다. 이어서 같은 대칭 키를 파생해 CLI 프로세스 메모리에서 원문을 복원한다. [CLI.approve](../../Sources/Keymole/CLI.swift) · [Approval과 GuardedValue.open](../../Sources/KeymoleCore/GuardedValue.swift)

## 승인한 뒤에는 프로그램이 원문을 받는다

승인 창에서 스크립트 이름을 확인해도 그 이름만으로 스크립트의 동작을 알 수는 없다. `run`의 기본 마스킹은 stdout과 stderr에 원문이 정확히 일치할 때만 가린다. 승인한 프로그램은 키를 인코딩하거나 네트워크로 전송할 수 있다. `apply`는 지정한 파일에 평문을 영구 저장하므로 이후 그 파일을 읽는 프로그램은 복호화 승인 없이도 값을 읽을 수 있다. 참조를 만료시키거나 폐기해도 이 복사본은 남는다. [OutputMasker](../../Sources/KeymoleCore/OutputMasker.swift) · [위협 모델](../THREAT_MODEL.md)
