// 用同一字号下 Demo 第一张和第五张的 uitest dumpLayout 检查横向越界。
const assert = require('node:assert/strict')
const { readFileSync } = require('node:fs')

const files = process.argv.slice(2)
assert.equal(files.length, 2, '用法: node tests/check-result-layout.cjs first.json fifth.json')

function horizontal(bounds) {
  const match = /^\[(-?\d+),-?\d+\]\[(-?\d+),-?\d+\]$/.exec(bounds)
  assert.ok(match, `无法解析布局边界 ${bounds}`)
  return [Number(match[1]), Number(match[2])]
}

function checkFrame(file, scene, rule) {
  const root = JSON.parse(readFileSync(file, 'utf8'))
  const expected = new Map([['场景：', scene], ['规则提示：', rule]])
  function visit(node) {
    const children = node.children ?? []
    const label = children[0]?.attributes.text ?? ''
    for (const [suffix, value] of expected) {
      if (!label.endsWith(suffix)) continue
      assert.equal(children[1]?.attributes.text, value, `${file} 中的${suffix}与预期不符`)
      const [left, right] = horizontal(node.attributes.bounds)
      for (const { attributes: text } of children) {
        // bounds 可能已被屏幕裁剪，必须检查文字的原始布局范围。
        const [x1, x2] = horizontal(text.origBounds)
        assert.ok(left <= x1 && x1 < x2 && x2 <= right,
          `${file} 「${text.text}」[${x1}, ${x2}] 超出内容区 [${left}, ${right}]`)
      }
      console.log(`${file} ${suffix}${value} ${children[1].attributes.origBounds} ✓`)
      expected.delete(suffix)
    }
    children.forEach(visit)
  }
  visit(root)
  assert.equal(expected.size, 0, `${file} 缺少 ${[...expected.keys()].join('、')}`)
}

checkFrame(files[0], '人行道', '未命中高风险规则')
checkFrame(files[1], '车辆', '命中危险规则')
