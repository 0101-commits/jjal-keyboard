# 움짤 키보드, 이어 만드는 규칙

- `Core/` = 규칙과 자료(한글 조합, 보관함, KLIPY, 공용 저장소 찾기). `Shared/` = 세 화면이 함께 쓰는 화면. `App/` 본체 앱, `Keyboard/` 키보드, `Messages/` iMessage 화면.
- 확인: `(cd Core && swift test)`, `tools/shots.sh`(견본 화면 촬영), `tools/uitest.sh`(가져오기, 키보드 켜기, 입력, 복사, iMessage 삽입을 시뮬레이터에서 그대로), `tools/ipa.sh`(설치 파일). GitHub 에서도 같은 일을 한다.
- 설치 파일은 `tools/ipa.sh` 로만 만든다. 임시 서명으로 공용 저장소 권한을 적어 두지 않으면 폰에서 키보드가 보관함을 못 읽는다.
- 공용 저장소 이름은 서명할 때 뒤에 팀 번호가 붙는다. 이름을 직접 쓰지 말고 `Box.find()` 를 쓴다.
- `library.json` 은 본체 앱만 쓴다. 키보드와 iMessage 는 `usage-*.json` 에만 적는다.
- 키보드는 메모리가 작다. 미리보기(200픽셀, 20장면)만 재생하고 장면을 모아 두지 않는다.
- KLIPY 이용 조건: 내 보관함과 섞지 않기, 순서 바꾸지 않기, 파일 저장하지 않기, 검색칸에 「Search KLIPY」, 기기에서 직접 요청. 키는 저장소에 올리지 않는다.
- 키보드에서 다른 앱을 여는 버튼을 넣지 않는다(애플 심사 지침 4.4.1).
- 방송이나 연예인 움짤을 저장소나 앱에 넣지 않는다. 견본은 `App/Demo.swift` 가 그린다.
- 화면 글은 우리말, 나열은 쉼표, 바탕은 밝게만.

## 이어서 할 일 (2026-12-24 기준, 끝난 줄은 지운다)

`ios-first` 가지, PR #1. 아직 병합도 배포도 하지 않았다. 사용자 지시는 「아이폰 움짤 자판 앱 구축. 배포까지 진행」이므로, 검사가 모두 통과하고 화면에 이상이 없으면 묻지 않고 병합한다.

1. 검사 결과를 본다: `gh api "repos/0101-commits/jjal-keyboard/actions/runs?per_page=5" --jq '.workflow_runs[]|[.id,.head_branch,.head_sha[0:7],.status,.conclusion]|@tsv'`. `core` 와 `ipa` 는 통과했다. `shots`(견본 화면)와 `keyboard`(시뮬레이터에서 가져오기, 키보드 켜기, 입력, 복사, iMessage 삽입)는 아직 통과한 적이 없다.
2. 화면을 받아 한 장씩 눈으로 본다. PR 검사가 끝날 때마다 `screens` 가지에 새로 올라온다: `git fetch -q origin screens && git worktree add -f --detach ../screens FETCH_HEAD`. 견본 화면은 `ios-shots/shots`, 시뮬레이터 시험은 `ios-keyboard/shots/ui`, 실패 기록은 `ios-*/build/*.log` 와 `ios-core/core.log`. 커밋 글에 적힌 번호가 지금 커밋과 같은지 먼저 본다. 잘못된 곳을 고치고 다시 올린다.
3. 병합한다: `gh api -X PUT repos/0101-commits/jjal-keyboard/pulls/1/merge -f merge_method=squash`. main 검사가 모두 통과하면 `release` 작업이 `latest` 릴리스에 `Jjal.ipa` 와 `source.json` 을 올린다.
4. 배포를 확인한다: `https://github.com/0101-commits/jjal-keyboard/releases/download/latest/source.json` 이 열리는지, 그 안의 버전과 크기가 `Jjal.ipa` 와 같은지 본다.
5. 사용자에게 알린다: 폰에 설치하는 순서(README), 폰에서 확인할 것(아래), KLIPY 키 받는 곳(https://partner.klipy.com, 키는 앱 설정에 직접 넣고 대화창에는 쓰지 않는다).

알아 둘 것:

- 클라우드에서는 `gh pr`, `gh issue` 가 막힌다. `gh api repos/...` 를 쓴다. 가지 지우기도 막힌다.
- 맥이 없어도 된다. 빌드와 시험은 GitHub 의 맥이 한다. 맥 실행이 `not acquired by Runner` 로 끝나면 빈 맥이 없는 것이다. 코드 문제가 아니다. `gh api -X POST repos/0101-commits/jjal-keyboard/actions/runs/<번호>/rerun-failed-jobs` 로 다시 건다. 계속 밀리면 `runs-on` 을 인텔 맥(`macos-26-intel`)으로 바꾼다. 바로 배정되지만 몇 배 느리다.
- 검사가 도는 중에 같은 가지에 올리면 돌던 검사가 취소된다. 글만 고칠 때는 커밋 글에 `[skip ci]` 를 넣는다.
- 공개 저장소다. 개인 정보, 업무 내용, KLIPY 키를 올리지 않는다.
- 정한 것: 저장소는 공개, KLIPY 키는 앱 설정에서 직접 넣는다. 키는 아직 없다.
- 폰에서만 확인되는 것(확인 전): 카카오톡에서 움짤이 움직이는지, iMessage 삽입, 무료 서명 뒤 키보드가 보관함을 읽는지, 실제 키보드 메모리, 진짜 KLIPY 검색.
