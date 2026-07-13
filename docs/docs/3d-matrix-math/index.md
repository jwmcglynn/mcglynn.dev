---
title: Matrix math for 3D graphics
route: /docs/3d-matrix-math
kind: doc
summary: A convention-first reference for affine transforms, vector orientation, storage layout, handedness, and composition.
updated: 2026-07-12
order: 20
---

Matrix discussions become confusing when algebra, memory layout, coordinate-system handedness, and API notation are treated as one choice. They are separate choices. State each one before reading or writing a transform.

## Conventions used here

Unless a section says otherwise, this note uses:

- four-component column vectors;
- vectors transformed as $$\mathbf{v}' = \mathbf{M}\mathbf{v}$$;
- zero-based element notation $$m_{row,column}$$; and
- a right-handed basis for geometric examples.

The equations do not prescribe an in-memory layout. A program may store the same mathematical matrix in row-major or column-major order as long as indexing, upload, and multiplication agree.

## A 4 by 4 affine transform

With the column-vector convention, a 3D affine transform is:

$$
\mathbf{M} =
\begin{bmatrix}
r_{00} & r_{01} & r_{02} & t_x \\
r_{10} & r_{11} & r_{12} & t_y \\
r_{20} & r_{21} & r_{22} & t_z \\
0 & 0 & 0 & 1
\end{bmatrix}
=
\begin{bmatrix}
\mathbf{R} & \mathbf{t} \\
\mathbf{0}^{T} & 1
\end{bmatrix}.
$$

The upper-left $$3 \times 3$$ block contains the linear transform. The rightmost column contains translation. A position uses homogeneous coordinate $$w=1$$, so translation applies. A direction uses $$w=0$$, so translation does not apply.

$$
\begin{bmatrix}\mathbf{p}' \\ 1\end{bmatrix}
=
\mathbf{M}
\begin{bmatrix}\mathbf{p} \\ 1\end{bmatrix},
\qquad
\begin{bmatrix}\mathbf{d}' \\ 0\end{bmatrix}
=
\mathbf{M}
\begin{bmatrix}\mathbf{d} \\ 0\end{bmatrix}.
$$

## Vector convention is not storage layout

Two independent questions often share the words "row" and "column":

1. Does the algebra use column vectors on the right or row vectors on the left?
2. Are consecutive values in memory taken from a matrix row or a matrix column?

The first question changes how equations and composition are written. The second changes only the mapping from two-dimensional indices to a linear array.

For a four-column matrix stored in row-major order:

```cpp
offset = row * 4 + column;
```

For the same matrix stored in column-major order:

```cpp
offset = column * 4 + row;
```

Neither formula tells you whether the program computes `M * v` or `v * M`.

## Column-vector algebra

Column vectors are written vertically and transformed on the right:

$$
\mathbf{v}' = \mathbf{M}\mathbf{v}.
$$

If a point moves from model to world, then world to view, then view to projection, composition reads right to left:

$$
\mathbf{p}_{projection}
=
\mathbf{P}_{projection \leftarrow view}
\mathbf{V}_{view \leftarrow world}
\mathbf{M}_{world \leftarrow model}
\mathbf{p}_{model}.
$$

In code:

```cpp
mat4 projectionFromModel =
    projectionFromView * viewFromWorld * worldFromModel;
vec4 projected = projectionFromModel * modelPoint;
```

The adjacent coordinate-space names act like units: `viewFromWorld * worldFromModel` composes, while `worldFromModel * projectionFromView` does not describe a meaningful chain.

## Row-vector algebra

Row-vector algebra writes the vector on the left:

$$
\mathbf{v}' = \mathbf{v}\mathbf{M}.
$$

The equivalent affine matrix is the transpose of the column-vector form:

$$
\mathbf{M}_{row} =
\begin{bmatrix}
\mathbf{R}^{T} & \mathbf{0} \\
\mathbf{t}^{T} & 1
\end{bmatrix}.
$$

Composition then reads left to right:

```cpp
mat4 modelToProjection =
    modelToWorld * worldToView * viewToProjection;
vec4 projected = modelPoint * modelToProjection;
```

Transposing every matrix and reversing the multiplication side produces the same geometric transform. Problems arise when code copies a matrix from one convention into another without the corresponding transpose or order change.

## Composition order

Matrix multiplication is not commutative. Translation followed by rotation usually differs from rotation followed by translation.

For column vectors, "translate, then rotate" is:

$$
\mathbf{p}' = \mathbf{R}\mathbf{T}\mathbf{p}.
$$

For row vectors, the same operations are:

$$
\mathbf{p}' = \mathbf{p}\mathbf{T}^{T}\mathbf{R}^{T}.
$$

When debugging a chain, write the source and destination space into every name. If adjacent spaces do not match, the chain is wrong before any arithmetic begins.

## Handedness is another independent choice

A coordinate system's handedness describes the orientation of its basis. It is independent of storage layout and independent of whether vectors are written as rows or columns.

For a right-handed orthonormal basis:

$$
\hat{\mathbf{x}} \times \hat{\mathbf{y}} = \hat{\mathbf{z}}.
$$

For the corresponding left-handed labeling:

$$
\hat{\mathbf{x}} \times \hat{\mathbf{y}} = -\hat{\mathbf{z}}.
$$

![Right-handed and left-handed coordinate systems](3D_Cartesian_Coodinate_Handedness.jpg)

*Image credit: [Primalshell](https://commons.wikimedia.org/wiki/File:3D_Cartesian_Coodinate_Handedness.jpg).*

A handedness conversion normally reflects one axis. A reflection has negative determinant, so it cannot be represented by rotation alone. Projection and screen conventions can also flip an axis, which is why a pipeline may use a right-handed world but a different orientation after projection.

## Rigid transforms and their inverse

A rigid transform has an orthonormal rotation block $$\mathbf{R}$$ and a translation $$\mathbf{t}$$. Orthonormal means:

$$
\mathbf{R}^{T}\mathbf{R}=\mathbf{I},
\qquad
\det(\mathbf{R})=+1.
$$

The determinant condition excludes reflections. Because $$\mathbf{R}^{-1}=\mathbf{R}^{T}$$, the inverse is:

$$
\begin{bmatrix}
\mathbf{R} & \mathbf{t} \\
\mathbf{0}^{T} & 1
\end{bmatrix}^{-1}
=
\begin{bmatrix}
\mathbf{R}^{T} & -\mathbf{R}^{T}\mathbf{t} \\
\mathbf{0}^{T} & 1
\end{bmatrix}.
$$

```cpp
// Column-vector algebra. Storage layout depends on the matrix type.
mat4 inverseRigid(mat4 transform) {
  mat3 inverseRotation = transpose(mat3(transform));
  vec3 translation = vec3(transform[3]);

  mat4 result = mat4(inverseRotation);
  result[3] = vec4(-inverseRotation * translation, 1.0);
  return result;
}
```

The indexing in that pseudocode is GLM-style, where `transform[3]` selects the fourth column. It is an API indexing choice, not a universal C++ rule.

## Practical validation

For a candidate rigid column-vector transform:

1. Confirm the affine last row is approximately $$[0,0,0,1]$$.
2. Confirm each of the first three basis columns has squared length approximately 1.
3. Confirm each pair of basis columns has dot product approximately 0.
4. Confirm the determinant of the $$3 \times 3$$ block is approximately +1 for a proper rotation.

Use tolerances appropriate to the numeric scale. Exact floating-point equality is rarely correct after a sequence of operations.

Do not use the sum of absolute vector components as a unit-length test. A unit vector such as $$(1/\sqrt{2},1/\sqrt{2},0)$$ has an absolute-component sum of $$\sqrt{2}$$, not 1.

## Checklist for an unfamiliar API

Before composing transforms, answer these questions from code or documentation:

- Are positions written as column vectors or row vectors?
- Which side multiplies the vector?
- Does the API's index operator select a row or a column?
- Is serialized or uploaded memory row-major or column-major?
- What are the source and destination spaces for each matrix?
- What are the world, camera, clip, and screen handedness conventions?
- Is the depth range and screen Y direction relevant at the current stage?

These answers are more reliable than saying an API "uses row-major matrices," because that phrase may refer to algebra, indexing, or storage.

## Related note and sources

- [Coordinate systems](/docs/coordinate-systems) applies these conventions to orthonormal bases and transform naming.
- [Naming Convention for Matrix Math](https://www.sebastiansylvan.com/post/matrix_naming_convention/)
- [Inverse matrix of a rotation and translation transform](http://www.cg.info.hiroshima-cu.ac.jp/~miyazaki/knowledge/teche53.html)
- [Stanford CS 248 rigid-transform inverse](http://www.graphics.stanford.edu/courses/cs248-98-fall/Final/q4.html)
