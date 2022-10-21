/* eslint-disable react/prop-types,import/no-unresolved */
import React from 'react'

export default function Figure({ src, caption, children }) {
  return (
    <figure>
      {children}
      <figcaption>{`[Figure: ${caption}]`}</figcaption>
    </figure>
  )
}
