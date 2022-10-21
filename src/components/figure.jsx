/* eslint-disable react/prop-types,import/no-unresolved */
import React from 'react'

export default function Figure({ src, caption, children }) {
  return (
    <figure>
      {children}
      <figcaption style={{ textAlign: "center" }}>{`[Figure: ${caption}]`}</figcaption>
    </figure>
  )
}
