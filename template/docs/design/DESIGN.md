---
# 设计 token：这里的值是唯一权威，代码里只引用 token 名，不写字面量。
# 结构参照 google-labs-code/design.md 规范（alpha）。下面全是占位值，按项目替换。
# token 按“用途”命名（bg-card、text-muted），不要按“值”命名（blue-500）。
version: alpha
name: <项目名>
colors:
  primary: "#2D6FF2"
  bg-page: "#FFFFFF"
  bg-card: "#F7F8FA"
  text-default: "#1F2329"
  text-muted: "#646A73"
  border: "#DEE0E3"
  danger: "#D83931"
typography:
  body:
    fontFamily: "<填写，中文场景记得写中文字体回退>"
    fontSize: 14px
    lineHeight: 1.6
  heading:
    fontFamily: "<填写>"
    fontSize: 20px
    fontWeight: 600
rounded:
  sm: 4px
  md: 8px
spacing:
  xs: 4px
  sm: 8px
  md: 16px
  lg: 24px
---

# 设计系统

## Overview
<!-- 三五句话说清楚整体气质：给谁用、什么场景、要什么感觉、不要什么感觉。没有具体 token 覆盖的决定，按这里的方向来。 -->

## Colors
- `primary` 每个屏幕只用于一个最主要的操作。
- 

## Typography
- 中文正文行高不低于 1.6；中英文混排时英文和数字使用同一字体族的西文字形。
- 

## Layout
- 间距只用 `spacing` 里的档位。
- 

## Components
<!-- 列出已有组件和它们的位置，agent 做新页面时先在这里找。 -->
| 组件 | 位置 | 变体 | 什么时候用 |
|---|---|---|---|
| Button | `<路径>` | primary / secondary / text | |

## 范例页面
<!-- 做新页面时参照的“标准答案”。挑一两个做得最好的页面。 -->
- 列表页：`<路径>`
- 表单页：`<路径>`

## Do's and Don'ts
- 用已有组件，不要用原生元素加字面量样式重新拼一个。
- 不要在业务代码里写颜色值、像素值；需要新值时先加 token。
- 空状态、加载中、出错三种状态每个页面都要有。
- 文案用中文全角标点，数字和英文前后不加空格（或加，选一个写死在这里）。
