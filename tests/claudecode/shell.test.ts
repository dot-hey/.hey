import { expect, test } from 'claude-code/testing'
import { commandsOf } from '../hooks/lib/shell.js'

const texts = (command: string) => commandsOf(command).map((one) => one.text)

// Golden

test('each command of a call is one of its own, wherever the shell ends it', () => {
  expect(texts('a 1; b 2 && c 3 || d 4\ne 5 & f 6')).toEqual(['a 1', 'b 2', 'c 3', 'd 4', 'e 5', 'f 6'])
})

test('the commands of a pipe are one pipeline', () => {
  expect(commandsOf('npm test 2>&1 | tail -5; ls').map(({ text, pipeline }) => ({ text, pipeline }))).toEqual([{ text: 'npm test 2>&1', pipeline: 0 }, { text: 'tail -5', pipeline: 0 }, { text: 'ls', pipeline: 1 }])
})

test('what leads to a command is left out', () => {
  for (const lead of ['A=1 B="x y" ', 'sudo ', 'time ', 'env X=1 ', 'timeout 5 ', 'if ', '! ', '{ ', '( ', 'do ', 'nohup ']) expect(texts(lead + 'npm test')[0]).toMatch(/^npm test/)
  expect(texts('for f in a b; do cat $f; done')).toEqual(['cat $f'])
})

// Edge

test('text that only looks like a command is none', () => {
  expect(texts('echo "a; npm test && b"')).toEqual(['echo "a; npm test && b"'])
  expect(texts("cat > f <<'E'\nnpm test\nbash hey link\nE\nls")).toEqual(['cat > f', 'ls'])
  expect(texts('ls # npm test; b')).toEqual(['ls'])
  expect(texts('echo a\\; b')).toEqual(['echo a\\; b'])
})

test('a command over several lines is one', () => {
  expect(texts('bash hey features:create "X" \\\n  --description "a\nb"')).toEqual(['bash hey features:create "X"   --description "a\nb"'])
})

test('several heredocs, one with its tabs, all end where they should', () => {
  expect(texts('a <<-X && b <<Y\n\tnpm test\n\tX\nnpm test\nY\nc')).toEqual(['a', 'b', 'c'])
})

test('what is cut short or empty never throws', () => {
  for (const text of ['', '   ', 'echo "a', "cat <<'E'\nx", '$(', '| ;', '\\', undefined]) expect(() => commandsOf(text)).not.toThrow()
  expect(commandsOf('')).toEqual([])
})

// Adversarial

test('a very long command is read in no time', () => {
  const started = Date.now()
  expect(commandsOf('echo "' + 'a; '.repeat(50000) + '"; ls')).toHaveLength(2)
  commandsOf('('.repeat(50000))
  expect(Date.now() - started).toBeLessThan(1000)
})
