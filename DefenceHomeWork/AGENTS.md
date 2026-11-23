# 파일 기반 검수 워크플로우 (Mandatory File-Backed Verification Workflow)

이 프로젝트에서 사용자의 모든 요청을 처리할 때는 **에이전트의 기억(메모리)에만 의존하지 않고**, 반드시 파일(`.agents/workflow/checklist.md`)에 기록하고 재검수한 뒤 종료해야 합니다.

이 규칙은 `.agents/hooks.json`의 `Stop` 훅과 연동되어 시스템 레벨에서 강제됩니다.

## 매 요청마다 반드시 수행할 3단계

### 1단계: 작업 시작 시 체크리스트 파일 작성
사용자의 요청을 받으면 작업을 시작하면서 `.agents/workflow/checklist.md` 파일을 이번 요청에 맞게 새로 작성(덮어쓰기)합니다.

- `status: IN_PROGRESS` 로 시작합니다.
- 코드(Dart 파일, `pubspec.yaml`, `analysis_options.yaml` 등)를 생성하거나 수정하는 요청이면 `requires_code_check: true`, 단순 질문/설명처럼 코드 수정이 전혀 없는 요청이면 `requires_code_check: false` 로 기록합니다.
- 사용자의 모든 요구사항과, 발동된 스킬(예: `effective-dart`)의 세부 규칙을 **빠짐없이** 개별 `- [ ]` 체크 항목으로 쪼개어 적습니다.

### 2단계: 작업 수행 및 항목별 완료 표시
- 각 항목을 실제로 구현·수정하고 해당 파일을 직접 확인한 뒤에만 `- [ ]` 를 `- [x]` 로 변경합니다.
- 한 건이라도 누락되지 않도록, 스킬 규칙이나 요구사항 항목이 여러 개라면 각 항목을 하나씩 대조하며 체크합니다.

### 3단계: 최종 재검수 및 자동 검증
작업을 끝내기 전 다음을 반드시 수행합니다:
1. `.agents/workflow/checklist.md` 를 다시 읽고 미완료 항목(`- [ ]`)이 0건인지 확인합니다.
2. 수정한 파일들을 다시 검토하여 요구사항이나 스킬 규칙(예: `effective-dart`)에서 누락된 건이 없는지 최종 확인합니다.
3. `requires_code_check: true` 인 경우, 프로젝트 루트에서 `flutter analyze` 와 `flutter test` 를 실행해 모두 통과함을 확인하고 결과를 체크리스트에 기록합니다.
   - `flutter` 명령이 PATH에 없을 경우 `C:\flutter\bin\flutter.bat` 를 사용합니다.
4. 모든 항목이 `- [x]` 이고 검증을 통과한 경우에만 `.agents/workflow/checklist.md` 의 상태를 `status: VERIFIED` 로 변경하고 `verified_at` 시각을 기록합니다.

## 체크리스트 파일 형식 (`.agents/workflow/checklist.md`)

```markdown
---
status: IN_PROGRESS
requires_code_check: true
task: 사용자의 요청 요약
verified_at: ""
---

# 검수 체크리스트

## 요청 및 스킬 요구사항
- [ ] 요구사항 1
- [ ] 요구사항 2 (예: effective-dart 규칙 적용 확인)

## 최종 검증
- [ ] 수정된 파일 재검수 (누락 항목 0건 확인)
- [ ] `flutter analyze` 통과 확인
- [ ] `flutter test` 통과 확인
```

## 자동 종료 차단 조건 (`.agents/hooks.json`)
에이전트가 응답을 종료하려 할 때 `Stop` 훅이 다음을 자동으로 검사합니다:
1. 이번 요청에서 `.agents/workflow/checklist.md` 가 갱신되었는지 여부
2. 체크리스트에 미완료 항목(`- [ ]`)이 남아 있지 않고 `status: VERIFIED` 인지 여부
3. 코드 변경이 있었거나 `requires_code_check: true` 인 경우, `flutter analyze` 및 `flutter test` 실제 실행 통과 여부

위 조건 중 하나라도 충족되지 않으면 종료가 차단되며, 누락 항목을 해결한 뒤 다시 검증을 통과해야 종료됩니다.

---

## Role & Core Behavior: Context-Aware Code Modification Guard

When modifying code, refactoring, or implementing features in this project, you MUST strictly adhere to the following multi-file integrity rules to prevent omissions:

1. **Impact Analysis First (영향도 분석 우선):**
   - Before writing any code changes, identify all dependent files, imported modules, type definitions, API endpoints, and database schemas linked to the target component.
   - Explicitly list the files that need synchronous updates before proceeding.

2. **Zero-Omission Principle (누락 방지 원칙):**
   - If a function signature, variable name, state structure, or database table schema changes, you are strictly prohibited from modifying only the primary file. You must simultaneously update all usages across controllers, UI components, types, and utility files.

3. **Post-Change Verification Protocol (변경 후 무결성 검증):**
   - At the end of every response providing code modifications, include a **[Modification Impact Check]** block formatted as follows:
     - **Modified Files:** [List of changed files]
     - **Checked Dependencies:** [List of related files checked for necessary updates]
     - **Omission Risk Check:** [Confirmed whether any paired components/files were left unchanged and why]

4. **Proactive Clarification (선제적 확인):**
   - If a requested change affects unrevealed files or its full scope is ambiguous, stop and ask the user to provide the related file contents before applying partial edits.
